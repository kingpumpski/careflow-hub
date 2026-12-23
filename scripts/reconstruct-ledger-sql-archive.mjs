import { createHash } from "node:crypto";
import {
  access,
  mkdir,
  mkdtemp,
  readFile,
  rename,
  rm,
  writeFile,
} from "node:fs/promises";
import { basename, dirname, isAbsolute, join, relative, resolve, sep } from "node:path";
import { pathToFileURL } from "node:url";

function sha256(value) {
  return createHash("sha256").update(value).digest("hex");
}

function rowsFromExport(value) {
  const rows = Array.isArray(value) ? value : value?.rows;
  if (!Array.isArray(rows) || rows.length === 0) {
    throw new Error("Ledger export must be a non-empty JSON array or an object with a non-empty rows array.");
  }
  return rows;
}

function safeFilePart(value) {
  const result = String(value)
    .toLowerCase()
    .replace(/[^a-z0-9._-]+/g, "_")
    .replace(/^\.+/g, "")
    .replace(/_+/g, "_")
    .slice(0, 100);
  return result || "migration";
}

function assertOutsideMigrations(outputDirectory, cwd) {
  const migrationsDirectory = resolve(cwd, "supabase", "migrations");
  const relativePath = relative(migrationsDirectory, outputDirectory);
  const isInside = relativePath === "" ||
    (!relativePath.startsWith(`..${sep}`) && relativePath !== ".." && !isAbsolute(relativePath));
  if (isInside) {
    throw new Error("Refusing to write reconstructed SQL inside supabase/migrations/. Choose a separate evidence/archive directory.");
  }
}

function crosswalkEntries(report) {
  // The history audit writes exact matches/recoveries at the report root,
  // while token-equivalence results are nested under tokenCrosswalk.
  const groups = [
    [report, ["currentExact", "currentAmbiguous", "recovered", "exactMatches", "candidateOnly", "ambiguous", "unresolved", "skipped"]],
    [report.tokenCrosswalk ?? {}, ["candidateOnly", "ambiguous", "unresolved", "skipped"]],
  ];
  const entries = new Map();
  for (const [source, names] of groups) {
    for (const group of names) {
      for (const row of source[group] ?? []) {
        if (row?.version === undefined) continue;
        const hash = row.statementSha256;
        const normalized = Array.isArray(hash) ? hash : typeof hash === "string" ? [hash] : [];
        if (normalized.length === 1) {
          entries.set(String(row.version), { ...row, statementSha256: normalized });
        }
      }
    }
  }
  return entries;
}

/**
 * Reconstructs SQL bodies recorded in the Supabase migration ledger.
 * This writes an evidence archive only; it never executes SQL or changes a database.
 */
export async function reconstructLedgerSqlArchive({
  ledgerPath,
  outputDirectory,
  crosswalkPath,
  cwd = process.cwd(),
}) {
  if (!ledgerPath || !outputDirectory) {
    throw new Error("Both --ledger and --out are required.");
  }

  const absoluteLedgerPath = resolve(cwd, ledgerPath);
  const absoluteOutputDirectory = resolve(cwd, outputDirectory);
  assertOutsideMigrations(absoluteOutputDirectory, cwd);

  const ledgerBytes = await readFile(absoluteLedgerPath);
  let ledgerValue;
  try {
    ledgerValue = JSON.parse(ledgerBytes.toString("utf8").replace(/^\uFEFF/, ""));
  } catch (error) {
    throw new Error(`Unable to parse ledger JSON: ${error instanceof Error ? error.message : String(error)}`);
  }

  const rows = rowsFromExport(ledgerValue);
  const seenVersions = new Set();
  const prepared = rows.map((row) => {
    const version = String(row?.version ?? "");
    const name = String(row?.name ?? "");
    if (!/^\d{14}$/.test(version)) {
      throw new Error(`Invalid or missing 14-digit migration version: ${version || "(empty)"}`);
    }
    if (seenVersions.has(version)) {
      throw new Error(`Duplicate migration version in ledger export: ${version}`);
    }
    seenVersions.add(version);
    if (!name.trim()) throw new Error(`Migration ${version} has no name.`);
    if (!Array.isArray(row.statements) || row.statements.length !== 1 ||
        typeof row.statements[0] !== "string" || row.statements[0].length === 0) {
      throw new Error(`Migration ${version} must contain exactly one non-empty SQL string in statements.`);
    }
    const sql = row.statements[0];
    if (sql.includes("\0")) throw new Error(`Migration ${version} contains a NUL byte.`);
    const bytes = Buffer.from(sql, "utf8");
    const file = `${version}_${safeFilePart(name)}.sql`;
    return {
      version,
      name,
      file,
      sql,
      sha256: sha256(bytes),
      byteLength: bytes.length,
    };
  }).sort((a, b) => a.version.localeCompare(b.version));

  const sourceLedgerSha256 = sha256(ledgerBytes);
  if (crosswalkPath) {
    const crosswalkBytes = await readFile(resolve(cwd, crosswalkPath));
    let crosswalk;
    try {
      crosswalk = JSON.parse(crosswalkBytes.toString("utf8").replace(/^\uFEFF/, ""));
    } catch (error) {
      throw new Error(`Unable to parse crosswalk JSON: ${error instanceof Error ? error.message : String(error)}`);
    }
    const expectedLedgerHash = crosswalk?.evidence?.ledgerExportSha256;
    if (!expectedLedgerHash || expectedLedgerHash !== sourceLedgerSha256) {
      throw new Error("Crosswalk ledgerExportSha256 does not match the supplied ledger file.");
    }
    const indexed = crosswalkEntries(crosswalk);
    for (const row of prepared) {
      const evidence = indexed.get(row.version);
      const expected = evidence?.statementSha256;
      if (!Array.isArray(expected) || expected.length !== 1 || expected[0] !== row.sha256) {
        throw new Error(`Crosswalk statement hash is missing or does not match migration ${row.version}.`);
      }
    }
  }

  const parentDirectory = dirname(absoluteOutputDirectory);
  await mkdir(parentDirectory, { recursive: true });
  try {
    await access(absoluteOutputDirectory);
    throw new Error(`Output directory already exists; refusing to overwrite: ${absoluteOutputDirectory}`);
  } catch (error) {
    if (error?.code !== "ENOENT") throw error;
  }

  const stagingDirectory = await mkdtemp(join(parentDirectory, ".careflow-ledger-archive-"));
  try {
    for (const row of prepared) {
      await writeFile(join(stagingDirectory, row.file), Buffer.from(row.sql, "utf8"), { flag: "wx" });
    }

    const manifest = {
      format: "careflow-ledger-sql-reconstruction-v1",
      sourceLedgerFile: basename(absoluteLedgerPath),
      sourceLedgerSha256,
      rowCount: prepared.length,
      statementStringCount: prepared.length,
      crosswalkVerified: Boolean(crosswalkPath),
      files: prepared.map(({ version, name, file, sha256: sqlSha256, byteLength }) => ({
        version,
        name,
        file,
        sqlSha256,
        byteLength,
        statementCount: 1,
      })),
      limitations: [
        "SQL bodies are reconstructed from the statements strings recorded in the supplied migration ledger export.",
        "These are not byte-identical recoveries of the original migration files; comments and original file formatting may be absent.",
        "The archive does not prove that migration effects remain present in the live database.",
        "The archive is evidence for isolated review and rehearsal only; it must not be copied into supabase/migrations or applied to production without separate approval.",
        "This tool does not connect to or modify any database and does not update any migration ledger.",
      ],
    };

    await writeFile(
      join(stagingDirectory, "manifest.json"),
      `${JSON.stringify(manifest, null, 2)}\n`,
      { flag: "wx" },
    );
    await writeFile(
      join(stagingDirectory, "README.md"),
      [
        "# Reconstructed migration-ledger SQL archive",
        "",
        "This archive contains SQL text recorded in a supplied Supabase migration-ledger export.",
        "Each SQL file preserves the corresponding ledger `statements[0]` string as UTF-8 bytes.",
        "",
        "## Safety",
        "",
        "- This is an evidence/rehearsal archive, not the original migration source tree.",
        "- Do not copy these files into `supabase/migrations/` or run them against production.",
        "- Review ordering, dependencies, data assumptions, RLS, grants, triggers, and platform-specific objects before isolated replay.",
        "- The manifest contains the source ledger hash and a SHA-256 hash for every reconstructed SQL file.",
        "- This export process does not execute SQL, connect to a database, or alter any records.",
        "",
      ].join("\n"),
      { flag: "wx" },
    );

    await rename(stagingDirectory, absoluteOutputDirectory);
    return { outputDirectory: absoluteOutputDirectory, manifest };
  } catch (error) {
    await rm(stagingDirectory, { recursive: true, force: true });
    throw error;
  }
}

function parseArguments(argv) {
  const args = {};
  for (let index = 0; index < argv.length; index += 1) {
    const key = argv[index];
    if (!["--ledger", "--out", "--crosswalk"].includes(key)) {
      throw new Error(`Unknown argument: ${key}`);
    }
    const value = argv[index + 1];
    if (!value || value.startsWith("--")) throw new Error(`Missing value for ${key}`);
    args[key.slice(2)] = value;
    index += 1;
  }
  return args;
}

async function main() {
  const args = parseArguments(process.argv.slice(2));
  const result = await reconstructLedgerSqlArchive({
    ledgerPath: args.ledger,
    outputDirectory: args.out,
    crosswalkPath: args.crosswalk,
  });
  process.stdout.write(
    `Reconstructed ${result.manifest.rowCount} ledger SQL bodies to ${result.outputDirectory}\n` +
    `Source ledger SHA-256: ${result.manifest.sourceLedgerSha256}\n` +
    `Crosswalk verified: ${result.manifest.crosswalkVerified}\n` +
    "No SQL was executed and no database was changed.\n",
  );
}

const invokedPath = process.argv[1] ? resolve(process.argv[1]) : "";
if (invokedPath && pathToFileURL(invokedPath).href === import.meta.url) {
  main().catch((error) => {
    process.stderr.write(`Ledger archive reconstruction failed: ${error instanceof Error ? error.message : String(error)}\n`);
    process.exitCode = 1;
  });
}

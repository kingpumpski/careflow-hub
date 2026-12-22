import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { spawnSync } from "node:child_process";
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { auditMigrationStatements } from "./migration-statement-audit.mjs";
import { buildHistoricalTokenCrosswalk } from "./historical-token-provenance.mjs";

const MAX_GIT_BUFFER = 512 * 1024 * 1024;

function runGit(root, args, input) {
  const result = spawnSync("git", args, {
    cwd: root,
    input,
    encoding: input === undefined ? "utf8" : null,
    maxBuffer: MAX_GIT_BUFFER,
    windowsHide: true,
  });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    const stderr = result.stderr?.toString?.("utf8") ?? result.stderr ?? "";
    throw new Error(`git ${args[0]} failed: ${stderr.trim() || `exit ${result.status}`}`);
  }
  return result.stdout;
}

function sha256(value) {
  return createHash("sha256").update(value, "utf8").digest("hex");
}

function collectHistoricalMigrationObjects(root) {
  const log = runGit(root, [
    "log", "--all", "--format=@@%H", "--name-only", "--diff-filter=ACMRT",
    "--", "supabase/migrations",
  ]);
  const specs = new Map();
  let commit = null;
  for (const line of log.split("\n")) {
    if (line.startsWith("@@")) {
      commit = line.slice(2).trim();
      continue;
    }
    const path = line.trim();
    if (!commit || !path.startsWith("supabase/migrations/") || !path.endsWith(".sql")) continue;
    specs.set(`${commit}:${path}`, path);
  }
  const entries = [...specs.entries()];
  if (entries.length === 0) return new Map();
  const checked = runGit(
    root,
    ["cat-file", "--batch-check"],
    Buffer.from(`${entries.map(([spec]) => spec).join("\n")}\n`),
  ).toString("utf8").trim().split("\n");
  const inventory = new Map();
  entries.forEach(([, path], index) => {
    const [oid, type] = (checked[index] ?? "").split(" ");
    if (!oid || type !== "blob") return;
    const ids = inventory.get(path) ?? new Set();
    ids.add(oid);
    inventory.set(path, ids);
  });
  return inventory;
}

function readGitBlobs(root, objectIds) {
  if (objectIds.length === 0) return new Map();
  const output = runGit(root, ["cat-file", "--batch"], Buffer.from(`${objectIds.join("\n")}\n`));
  const blobs = new Map();
  let offset = 0;
  while (offset < output.length) {
    const newline = output.indexOf(10, offset);
    if (newline < 0) throw new Error("Malformed git cat-file batch header.");
    const header = output.subarray(offset, newline).toString("utf8").split(" ");
    offset = newline + 1;
    const [oid, type, sizeText] = header;
    const size = Number(sizeText);
    if (!oid || !Number.isSafeInteger(size) || size < 0 || offset + size > output.length) {
      throw new Error("Malformed git cat-file batch object.");
    }
    const bytes = output.subarray(offset, offset + size);
    offset += size;
    if (output[offset] !== 10) throw new Error("Malformed git cat-file batch object terminator.");
    offset += 1;
    if (type === "blob") blobs.set(oid, bytes.toString("utf8"));
  }
  return blobs;
}

/**
 * Search every migration SQL blob reachable from locally available Git refs.
 * The scan is read-only and compares exact UTF-8 SQL bytes. Fetch remote
 * branches/tags first if they are not already present in this clone.
 */
export async function runHistoricalMigrationProvenanceAudit(root = process.cwd(), ledgerPath) {
  if (!ledgerPath) throw new Error("Pass --ledger <path-to-exported-ledger.json>.");
  const ledgerBytes = await readFile(resolve(ledgerPath));
  const ledgerExportSha256 = createHash("sha256").update(ledgerBytes).digest("hex");
  const ledgerExport = JSON.parse(ledgerBytes.toString("utf8"));

  const objectInventory = collectHistoricalMigrationObjects(root);
  const objectIds = [...new Set([...objectInventory.values()].flatMap((ids) => [...ids]))];
  const blobs = readGitBlobs(root, objectIds);
  const historicalFiles = [];
  const blobEvidence = new Map();

  for (const [path, ids] of objectInventory) {
    for (const oid of ids) {
      const content = blobs.get(oid);
      if (content === undefined) continue;
      const digest = sha256(content);
      const key = JSON.stringify([path, digest]);
      if (!blobEvidence.has(key)) {
        const evidence = { path, sha256: digest, gitBlobIds: [] };
        historicalFiles.push({ name: path, content, contentSha256: digest, gitBlobIds: evidence.gitBlobIds });
        blobEvidence.set(key, evidence);
      }
      blobEvidence.get(key).gitBlobIds.push(oid);
    }
  }

  const historicalAudit = auditMigrationStatements({
    migrationFiles: historicalFiles,
    ledgerExport,
    ledgerExportSha256,
  });
  const tokenCrosswalk = buildHistoricalTokenCrosswalk({ exactAudit: historicalAudit, migrationFiles: historicalFiles, ledgerExport });
  const currentFiles = await import("./audit-migration-statements.mjs");
  const currentAudit = await currentFiles.runMigrationStatementAudit(root, ledgerPath);
  const rowKey = (row) => `${row.version}\\u0000${row.name}`;
  const currentExact = new Map(currentAudit.matched.map((row) => [rowKey(row), row]));
  const currentAmbiguous = new Map(currentAudit.ambiguous.map((row) => [rowKey(row), row]));
  const historyExact = new Map(historicalAudit.matched.map((row) => [rowKey(row), row]));
  const historyAmbiguous = new Map(historicalAudit.ambiguous.map((row) => [rowKey(row), row]));
  const unmatchedByKey = new Map(historicalAudit.unmatched.map((row) => [rowKey(row), row]));
  const duplicateVersions = new Set(historicalAudit.ledgerIntegrity.duplicateVersions.map((row) => row.version));

  const recovered = [];
  const unresolved = [];
  const ledgerRows = Array.isArray(ledgerExport) ? ledgerExport : ledgerExport?.rows;
  for (const row of ledgerRows ?? []) {
    const key = rowKey(row);
    if (duplicateVersions.has(row.version)) {
      unresolved.push({ version: row.version, name: row.name, reason: "duplicate-ledger-version-requires-manual-crosswalk" });
      continue;
    }
    if (currentExact.has(key)) continue;
    if (currentAmbiguous.has(key)) {
      unresolved.push({
        version: row.version,
        name: row.name,
        reason: "multiple-current-source-files-have-identical-content",
        candidateFiles: currentAmbiguous.get(key).candidateFiles,
      });
      continue;
    }
    const historical = historyExact.get(key);
    if (historical) {
      const evidence = blobEvidence.get(JSON.stringify([historical.source, historical.statementSha256[0]]));
      recovered.push({
        version: row.version,
        name: row.name,
        source: historical.source,
        statementSha256: historical.statementSha256[0],
        gitBlobIds: evidence?.gitBlobIds ?? [],
        match: "historical-exact-byte-content",
      });
      continue;
    }
    const ambiguous = historyAmbiguous.get(key);
    if (ambiguous) {
      unresolved.push({
        version: row.version,
        name: row.name,
        reason: "multiple-historical-source-files-have-identical-content",
        candidateFiles: ambiguous.candidateFiles,
      });
    } else {
      const unmatched = unmatchedByKey.get(key);
      unresolved.push({ version: row.version, name: row.name, reason: unmatched?.reason ?? "no-exact-source-match" });
    }
  }

  const refs = runGit(root, ["for-each-ref", "--format=%(refname)"]).trim().split("\n").filter(Boolean);
  const commitCount = Number(runGit(root, ["rev-list", "--count", "--all"]).trim() || 0);
  return {
    method: "exact-sha256-of-utf8-bytes-across-reachable-git-migration-blobs",
    evidence: {
      ledgerExportSha256,
      localGitRefsScanned: refs.length,
      reachableCommitCount: commitCount,
      historicalMigrationPaths: objectInventory.size,
      historicalMigrationBlobCount: blobs.size,
    },
    currentTree: currentAudit.summary,
    historicalReachableObjects: historicalAudit.summary,
    summary: {
      currentExactMatches: currentAudit.matched.length,
      historicallyRecoveredExactMatches: recovered.length,
      historicalAmbiguousMatches: unresolved.filter((row) => row.reason === "multiple-historical-source-files-have-identical-content").length,
      unresolvedRows: unresolved.length,
    },
    currentExact: currentAudit.matched,
    currentAmbiguous: currentAudit.ambiguous,
    recovered,
    unresolved,
    tokenCrosswalk,
    limitations: [
      "The scan covers only Git refs and objects already present in this local clone. Run git fetch --all --tags --prune first to include available remote branches and tags.",
      "A historical exact match proves that byte-identical SQL exists in reachable Git history; it does not prove that the SQL was deployed or that its effects remain present.",
      "A non-match does not prove a migration was unapplied. SQL may have originated outside this repository, been transformed, split, or exist in an unavailable archive.",
      "Multiple historical source paths with identical SQL are reported as ambiguous and require human review.",
      "The scan does not modify Git refs, migration files, the production database, or the production migration ledger. It never authorizes replay, repair, production DDL, or deployment.",
    ],
  };
}

function parseArgs(args) {
  const index = args.indexOf("--ledger");
  return { ledgerPath: index >= 0 ? args[index + 1] : null, json: args.includes("--json") };
}

function printReport(report) {
  console.log("CareFlow historical migration provenance audit (read-only)");
  console.log("Matching method: SHA-256 of exact UTF-8 SQL bytes across reachable Git migration blobs.");
  console.log(`Original ledger export SHA-256: ${report.evidence.ledgerExportSha256}`);
  for (const [key, value] of Object.entries(report.evidence)) console.log(`${key}: ${value}`);
  for (const [key, value] of Object.entries(report.summary)) console.log(`${key}: ${value}`);
  for (const row of report.recovered) console.log(`HISTORICAL EXACT ${row.version} ${row.name} -> ${row.source} [${row.gitBlobIds.join(", ")}]`);
  console.log("Historical token-equivalence crosswalk:");
  for (const [key, value] of Object.entries(report.tokenCrosswalk.summary)) console.log("token " + key + ": " + value);
  for (const row of report.tokenCrosswalk.candidateOnly) console.warn("TOKEN CANDIDATE ONLY " + row.version + " " + row.name + " -> " + row.source + " [" + row.gitBlobIds.join(", ") + "]");
  for (const row of report.tokenCrosswalk.ambiguous) console.warn("TOKEN AMBIGUOUS " + row.version + " " + row.name + " [" + row.reason + "]");
  for (const row of report.unresolved) console.warn(`UNRESOLVED ${row.version} ${row.name} [${row.reason}]`);
  console.log("Historical exact matches identify source evidence, not deployment evidence.");
  console.log("This report never authorizes migration repair, replay, production DDL or deployment.");
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const { ledgerPath, json } = parseArgs(process.argv.slice(2));
    const report = await runHistoricalMigrationProvenanceAudit(process.cwd(), ledgerPath);
    if (json) console.log(JSON.stringify(report, null, 2));
    else printReport(report);
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
}

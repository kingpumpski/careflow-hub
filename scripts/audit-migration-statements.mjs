import { readdir, readFile } from "node:fs/promises";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { auditMigrationStatements } from "./migration-statement-audit.mjs";

export async function runMigrationStatementAudit(root = process.cwd(), ledgerPath) {
  if (!ledgerPath) throw new Error("Pass --ledger <path-to-exported-ledger.json>.");
  const migrationsDir = join(root, "supabase", "migrations");
  const names = await readdir(migrationsDir);
  const migrationFiles = await Promise.all(
    names.filter((name) => name.endsWith(".sql")).map(async (name) => ({
      name,
      content: await readFile(join(migrationsDir, name), "utf8"),
    })),
  );
  const ledgerExport = JSON.parse(await readFile(resolve(ledgerPath), "utf8"));
  return auditMigrationStatements({ migrationFiles, ledgerExport });
}

function parseArgs(args) {
  const ledgerIndex = args.indexOf("--ledger");
  return { ledgerPath: ledgerIndex >= 0 ? args[ledgerIndex + 1] : null, json: args.includes("--json") };
}

function printReport(report) {
  console.log("CareFlow exact migration-statement provenance audit (read-only)");
  console.log("Matching method: SHA-256 of exact UTF-8 bytes; no SQL normalization.");
  for (const [key, value] of Object.entries(report.summary)) console.log(`${key}: ${value}`);
  for (const row of report.matched) console.log(`EXACT ${row.version} ${row.name} -> ${row.source}`);
  for (const row of report.ambiguous) console.warn(`AMBIGUOUS ${row.version} ${row.name}: ${row.candidateFiles.join(", ")}`);
  for (const row of report.unmatched) console.warn(`UNMATCHED ${row.version} ${row.name} [${row.reason}]`);
  console.log("Non-matches are unresolved evidence, not proof that a migration was unapplied.");
  console.log("This report never authorizes migration repair, production DDL or deployment.");
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const { ledgerPath, json } = parseArgs(process.argv.slice(2));
    const report = await runMigrationStatementAudit(process.cwd(), ledgerPath);
    if (json) console.log(JSON.stringify(report, null, 2));
    else printReport(report);
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
}

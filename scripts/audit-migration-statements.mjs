import { createHash } from "node:crypto";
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
  // Hash the untouched export bytes before parsing so the original evidence can
  // be independently identified even if JSON is later reformatted.
  const ledgerBytes = await readFile(resolve(ledgerPath));
  const ledgerExportSha256 = createHash("sha256").update(ledgerBytes).digest("hex");
  const ledgerExport = JSON.parse(ledgerBytes.toString("utf8"));
  return auditMigrationStatements({ migrationFiles, ledgerExport, ledgerExportSha256 });
}

function parseArgs(args) {
  const ledgerIndex = args.indexOf("--ledger");
  return { ledgerPath: ledgerIndex >= 0 ? args[ledgerIndex + 1] : null, json: args.includes("--json") };
}

function printReport(report) {
  console.log("CareFlow exact migration-statement provenance audit (read-only)");
  console.log("Matching method: SHA-256 of exact UTF-8 bytes; no SQL normalization.");
  if (report.evidence.ledgerExportSha256) {
    console.log(`Original ledger export SHA-256: ${report.evidence.ledgerExportSha256}`);
  }
  for (const [key, value] of Object.entries(report.summary)) console.log(`${key}: ${value}`);
  for (const version of report.ledgerIntegrity.duplicateVersions) {
    console.warn(`DUPLICATE LEDGER VERSION ${version.version}: ${version.rowCount} rows`);
  }
  for (const group of report.sourceIntegrity.duplicateTimestamps) {
    console.warn(`DUPLICATE SOURCE TIMESTAMP ${group.version}: ${group.sourceFiles.join(", ")}`);
  }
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

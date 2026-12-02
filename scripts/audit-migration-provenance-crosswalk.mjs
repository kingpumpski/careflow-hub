import { readdir, readFile } from "node:fs/promises";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { runMigrationStatementAudit } from "./audit-migration-statements.mjs";
import { buildTokenCandidateCrosswalk } from "./migration-provenance-crosswalk.mjs";

export async function runMigrationProvenanceCrosswalk(root = process.cwd(), ledgerPath) {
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
  const exactAudit = await runMigrationStatementAudit(root, ledgerPath);
  return buildTokenCandidateCrosswalk({ exactAudit, migrationFiles, ledgerExport });
}

function parseArgs(args) {
  const index = args.indexOf("--ledger");
  return { ledgerPath: index >= 0 ? args[index + 1] : null, json: args.includes("--json") };
}

function printReport(report) {
  console.log("CareFlow migration provenance crosswalk (read-only; candidate-only token layer)");
  console.log(`Original ledger export SHA-256: ${report.evidence.ledgerExportSha256 ?? "not supplied"}`);
  for (const [key, value] of Object.entries(report.summary)) console.log(`${key}: ${value}`);
  for (const row of report.filenameHints) {
    if (row.status === "filename-hint-only") console.log("FILENAME HINT ONLY " + row.version + " " + row.name + " -> " + row.candidateFiles[0]);
    else if (row.status === "ambiguous-filename-hint") console.warn("AMBIGUOUS FILENAME HINT " + row.version + " " + row.name + ": " + row.candidateFiles.join(", "));
  }
  for (const row of report.candidateOnly) {
    console.warn(`CANDIDATE ONLY ${row.version} ${row.name} -> ${row.source}`);
  }
  for (const row of report.ambiguous) {
    const files = (row.candidateFiles ?? []).map((item) => typeof item === "string" ? item : item.source).join(", ");
    console.warn(`AMBIGUOUS ${row.version} ${row.name}: ${row.reason ?? files}`);
  }
  for (const row of report.unresolved) console.warn(`UNRESOLVED ${row.version} ${row.name} [${row.reason}]`);
  for (const row of report.skipped) console.warn(`SKIPPED ${row.version} ${row.name} [${row.reason}]`);
  console.log("Token candidates are not verified provenance and do not authorize migration repair, replay, production DDL, or deployment.");
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const { ledgerPath, json } = parseArgs(process.argv.slice(2));
    const report = await runMigrationProvenanceCrosswalk(process.cwd(), ledgerPath);
    if (json) console.log(JSON.stringify(report, null, 2));
    else printReport(report);
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
}

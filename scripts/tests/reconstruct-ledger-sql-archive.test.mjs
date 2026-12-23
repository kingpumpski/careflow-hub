import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { mkdtemp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { reconstructLedgerSqlArchive } from "../reconstruct-ledger-sql-archive.mjs";

function sha256(value) {
  return createHash("sha256").update(value).digest("hex");
}

async function fixture(t, rows) {
  const cwd = await mkdtemp(join(tmpdir(), "careflow-ledger-archive-test-"));
  t.after(() => rm(cwd, { recursive: true, force: true }));
  const ledgerBytes = Buffer.from(JSON.stringify(rows, null, 2));
  await writeFile(join(cwd, "ledger.json"), ledgerBytes);
  const crosswalk = {
    evidence: { ledgerExportSha256: sha256(ledgerBytes) },
    currentExact: [],
    currentAmbiguous: [],
    recovered: [],
    tokenCrosswalk: { candidateOnly: [], ambiguous: [], unresolved: [], skipped: [] },
  };
  for (const row of rows) {
    crosswalk.tokenCrosswalk.unresolved.push({
      version: row.version,
      name: row.name,
      statementSha256: row.statements.map((sql) => sha256(Buffer.from(sql, "utf8"))),
    });
  }
  await writeFile(join(cwd, "crosswalk.json"), JSON.stringify(crosswalk));
  return cwd;
}

test("reconstructs ledger SQL bodies byte-for-byte and verifies every crosswalk hash", async (t) => {
  const rows = [
    { version: "20260102000000", name: "second migration", statements: ["SELECT 2;\n"] },
    { version: "20260101000000", name: "first migration", statements: ["CREATE TABLE x (id int);"] },
  ];
  const cwd = await fixture(t, rows);
  const result = await reconstructLedgerSqlArchive({
    ledgerPath: "ledger.json",
    crosswalkPath: "crosswalk.json",
    outputDirectory: "evidence/reconstructed-ledger",
    cwd,
  });

  assert.equal(result.manifest.rowCount, 2);
  assert.equal(result.manifest.crosswalkVerified, true);
  assert.equal(result.manifest.files[0].version, "20260101000000");
  assert.equal(result.manifest.files[1].version, "20260102000000");
  assert.equal(
    await readFile(join(cwd, "evidence/reconstructed-ledger/20260101000000_first_migration.sql"), "utf8"),
    rows[1].statements[0],
  );
  assert.equal(
    await readFile(join(cwd, "evidence/reconstructed-ledger/20260102000000_second_migration.sql"), "utf8"),
    rows[0].statements[0],
  );
  const manifest = JSON.parse(await readFile(join(cwd, "evidence/reconstructed-ledger/manifest.json"), "utf8"));
  assert.equal(manifest.sourceLedgerSha256, sha256(await readFile(join(cwd, "ledger.json"))));
});

test("rejects duplicate migration versions before writing an archive", async (t) => {
  const rows = [
    { version: "20260101000000", name: "one", statements: ["SELECT 1;"] },
    { version: "20260101000000", name: "two", statements: ["SELECT 2;"] },
  ];
  const cwd = await fixture(t, rows);
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      outputDirectory: "archive",
      cwd,
    }),
    /Duplicate migration version/,
  );
});

test("fails closed when a row does not contain exactly one SQL string", async (t) => {
  const rows = [
    { version: "20260101000000", name: "multi", statements: ["SELECT 1;", "SELECT 2;"] },
  ];
  const cwd = await fixture(t, rows);
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      outputDirectory: "archive",
      cwd,
    }),
    /exactly one non-empty SQL string/,
  );
});

test("rejects output inside supabase/migrations", async (t) => {
  const rows = [{ version: "20260101000000", name: "one", statements: ["SELECT 1;"] }];
  const cwd = await fixture(t, rows);
  await mkdir(join(cwd, "supabase", "migrations"), { recursive: true });
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      outputDirectory: "supabase/migrations/reconstructed",
      cwd,
    }),
    /Refusing to write reconstructed SQL inside supabase\/migrations/,
  );
});

test("rejects a crosswalk whose source ledger hash does not match", async (t) => {
  const rows = [{ version: "20260101000000", name: "one", statements: ["SELECT 1;"] }];
  const cwd = await fixture(t, rows);
  const crosswalk = JSON.parse(await readFile(join(cwd, "crosswalk.json"), "utf8"));
  crosswalk.evidence.ledgerExportSha256 = "0".repeat(64);
  await writeFile(join(cwd, "crosswalk.json"), JSON.stringify(crosswalk));
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      crosswalkPath: "crosswalk.json",
      outputDirectory: "archive",
      cwd,
    }),
    /ledgerExportSha256 does not match/,
  );
});

test("rejects a crosswalk statement hash mismatch", async (t) => {
  const rows = [{ version: "20260101000000", name: "one", statements: ["SELECT 1;"] }];
  const cwd = await fixture(t, rows);
  const crosswalk = JSON.parse(await readFile(join(cwd, "crosswalk.json"), "utf8"));
  crosswalk.tokenCrosswalk.unresolved[0].statementSha256 = ["0".repeat(64)];
  await writeFile(join(cwd, "crosswalk.json"), JSON.stringify(crosswalk));
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      crosswalkPath: "crosswalk.json",
      outputDirectory: "archive",
      cwd,
    }),
    /Crosswalk statement hash is missing or does not match/,
  );
});

test("does not overwrite an existing archive directory", async (t) => {
  const rows = [{ version: "20260101000000", name: "one", statements: ["SELECT 1;"] }];
  const cwd = await fixture(t, rows);
  await mkdir(join(cwd, "archive"));
  await writeFile(join(cwd, "archive", "keep.txt"), "keep");
  await assert.rejects(
    reconstructLedgerSqlArchive({
      ledgerPath: "ledger.json",
      outputDirectory: "archive",
      cwd,
    }),
    /Output directory already exists/,
  );
  assert.equal(await readFile(join(cwd, "archive", "keep.txt"), "utf8"), "keep");
});

test("verifies the actual historical audit report shape across exact, recovered, and token-crosswalk rows", async (t) => {
  const rows = [
    { version: "20260101000000", name: "current exact", statements: ["SELECT 1;"] },
    { version: "20260102000000", name: "historically recovered", statements: ["SELECT 2;"] },
    { version: "20260103000000", name: "token candidate", statements: ["SELECT 3;"] },
    { version: "20260104000000", name: "unresolved", statements: ["SELECT 4;"] },
  ];
  const cwd = await fixture(t, rows);
  const ledgerBytes = await readFile(join(cwd, "ledger.json"));
  const report = {
    evidence: { ledgerExportSha256: sha256(ledgerBytes) },
    currentExact: [{
      version: rows[0].version,
      name: rows[0].name,
      statementSha256: [sha256(rows[0].statements[0])],
    }],
    currentAmbiguous: [],
    recovered: [{
      version: rows[1].version,
      name: rows[1].name,
      statementSha256: sha256(rows[1].statements[0]),
    }],
    tokenCrosswalk: {
      candidateOnly: [{
        version: rows[2].version,
        name: rows[2].name,
        statementSha256: [sha256(rows[2].statements[0])],
      }],
      ambiguous: [],
      unresolved: [{
        version: rows[3].version,
        name: rows[3].name,
        statementSha256: [sha256(rows[3].statements[0])],
      }],
      skipped: [],
    },
  };
  await writeFile(join(cwd, "crosswalk.json"), JSON.stringify(report));
  const result = await reconstructLedgerSqlArchive({
    ledgerPath: "ledger.json",
    crosswalkPath: "crosswalk.json",
    outputDirectory: "evidence/full-report-shape",
    cwd,
  });
  assert.equal(result.manifest.rowCount, 4);
  assert.equal(result.manifest.crosswalkVerified, true);
});

import test from "node:test";
import assert from "node:assert/strict";
import { auditMigrationStatements } from "../migration-statement-audit.mjs";

test("matches exact single-statement SQL content independent of ledger filename", () => {
  const report = auditMigrationStatements({
    migrationFiles: [{ name: "20260101000000_source_name.sql", content: "CREATE TABLE public.sample (id uuid);" }],
    ledgerExport: [{ version: "20260102000000", name: "historical_alias", statements: ["CREATE TABLE public.sample (id uuid);"] }],
  });
  assert.equal(report.summary.exactContentMatches, 1);
  assert.equal(report.matched[0].source, "20260101000000_source_name.sql");
  assert.equal(report.matched[0].match, "exact-byte-content");
});

test("does not normalize whitespace or infer a content match", () => {
  const report = auditMigrationStatements({
    migrationFiles: [{ name: "20260101000000_source.sql", content: "SELECT 1;" }],
    ledgerExport: [{ version: "20260102000000", name: "renamed", statements: ["SELECT 1;\\n"] }],
  });
  assert.equal(report.summary.exactContentMatches, 0);
  assert.equal(report.unmatched[0].reason, "no-byte-identical-source-file");
});

test("reports duplicate identical source files as ambiguous", () => {
  const report = auditMigrationStatements({
    migrationFiles: [
      { name: "20260101000000_first.sql", content: "SELECT 1;" },
      { name: "20260101000001_second.sql", content: "SELECT 1;" },
    ],
    ledgerExport: [{ version: "20260102000000", name: "renamed", statements: ["SELECT 1;"] }],
  });
  assert.equal(report.summary.ambiguousContentMatches, 1);
  assert.equal(report.ambiguous[0].candidateFiles.length, 2);
});

test("does not concatenate multiple ledger statements into an invented source file", () => {
  const report = auditMigrationStatements({
    migrationFiles: [{ name: "20260101000000_source.sql", content: "CREATE TABLE x (id int);\\nCREATE INDEX x_id ON x(id);" }],
    ledgerExport: [{ version: "20260102000000", name: "split", statements: ["CREATE TABLE x (id int);", "CREATE INDEX x_id ON x(id);"] }],
  });
  assert.equal(report.unmatched[0].reason, "multiple-recorded-statements-not-compared-as-one-file");
});

test("marks absent statement payloads as unverified rather than unapplied", () => {
  const report = auditMigrationStatements({
    migrationFiles: [{ name: "20260101000000_source.sql", content: "SELECT 1;" }],
    ledgerExport: [{ version: "20260102000000", name: "no_payload", statements: [] }],
  });
  assert.equal(report.unmatched[0].reason, "no-statement-content-exported");
  assert.match(report.limitations[0], /does not prove/);
});

test("rejects malformed ledger export rows", () => {
  assert.throws(() => auditMigrationStatements({
    migrationFiles: [],
    ledgerExport: [{ version: 123, name: "bad", statements: [] }],
  }), /must contain string version and name/);
});

test("reports duplicate ledger versions without silently deduplicating rows", () => {
  const report = auditMigrationStatements({
    migrationFiles: [],
    ledgerExport: [
      { version: "20260102000000", name: "first", statements: [] },
      { version: "20260102000000", name: "second", statements: [] },
    ],
    ledgerExportSha256: "a".repeat(64),
  });
  assert.equal(report.summary.duplicateLedgerVersions, 1);
  assert.deepEqual(report.ledgerIntegrity.duplicateVersions, [
    { version: "20260102000000", rowCount: 2 },
  ]);
  assert.equal(report.evidence.ledgerExportSha256, "a".repeat(64));
});


test("reports duplicate 14-digit source migration timestamps without collapsing files", () => {
  const report = auditMigrationStatements({
    migrationFiles: [
      { name: "20260907140000_first.sql", content: "SELECT 1;" },
      { name: "20260907140000_second.sql", content: "SELECT 2;" },
      { name: "20260907140100_third.sql", content: "SELECT 3;" },
      { name: "not_a_timestamp.sql", content: "SELECT 4;" },
    ],
    ledgerExport: [],
  });
  assert.equal(report.summary.duplicateSourceTimestamps, 1);
  assert.deepEqual(report.sourceIntegrity.duplicateTimestamps, [{
    version: "20260907140000",
    sourceFiles: ["20260907140000_first.sql", "20260907140000_second.sql"],
  }]);
  assert.equal(report.summary.sourceFiles, 4);
});

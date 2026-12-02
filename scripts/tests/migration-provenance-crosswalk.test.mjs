import test from "node:test";
import assert from "node:assert/strict";
import { buildMigrationFilenameHints, buildTokenCandidateCrosswalk } from "../migration-provenance-crosswalk.mjs";

function exactAudit(unmatched) {
  return {
    method: "sha256-exact-utf8-bytes-no-normalization",
    evidence: { ledgerExportSha256: "export-hash" },
    summary: { ledgerRows: unmatched.length, exactContentMatches: 0 },
    matched: [],
    ambiguous: [],
    unmatched,
  };
}

test("classifies one token-equivalent source as candidate only", () => {
  const ledgerExport = [{ version: "1", name: "legacy_name", statements: ["CREATE TABLE public.x (id uuid);"] }];
  const report = buildTokenCandidateCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "legacy_name", statementCount: 1, statementSha256: ["sql-hash"] }]),
    migrationFiles: [{ name: "20260101000000_create_x.sql", content: " create /* spacing */ table public.x ( id uuid ) ; " }],
    ledgerExport,
  });
  assert.equal(report.candidateOnly.length, 1);
  assert.equal(report.candidateOnly[0].source, "20260101000000_create_x.sql");
  assert.equal(report.candidateOnly[0].status, "candidate-only");
  assert.equal(report.summary.tokenCandidateOnly, 1);
});

test("does not choose between multiple token-equivalent source files", () => {
  const ledgerExport = [{ version: "1", name: "legacy_name", statements: ["SELECT 1;"] }];
  const report = buildTokenCandidateCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "legacy_name", statementCount: 1, statementSha256: ["sql-hash"] }]),
    migrationFiles: [
      { name: "one.sql", content: "select 1;" },
      { name: "two.sql", content: " SELECT 1 ; " },
    ],
    ledgerExport,
  });
  assert.equal(report.ambiguous.length, 1);
  assert.equal(report.candidateOnly.length, 0);
});

test("marks source reuse across ledger rows as ambiguous", () => {
  const ledgerExport = [
    { version: "1", name: "first", statements: ["SELECT 1;"] },
    { version: "2", name: "second", statements: [" select 1 ;"] },
  ];
  const report = buildTokenCandidateCrosswalk({
    exactAudit: exactAudit([
      { version: "1", name: "first", statementCount: 1, statementSha256: ["hash-1"] },
      { version: "2", name: "second", statementCount: 1, statementSha256: ["hash-2"] },
    ]),
    migrationFiles: [{ name: "one.sql", content: "select 1;" }],
    ledgerExport,
  });
  assert.equal(report.candidateOnly.length, 0);
  assert.equal(report.ambiguous.length, 2);
  assert.equal(report.sourceReuseConflicts.length, 1);
});

test("skips rows with multiple exported statements", () => {
  const ledgerExport = [{ version: "1", name: "multi", statements: ["SELECT 1;", "SELECT 2;"] }];
  const report = buildTokenCandidateCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "multi", statementCount: 2, statementSha256: ["a", "b"] }]),
    migrationFiles: [{ name: "one.sql", content: "SELECT 1; SELECT 2;" }],
    ledgerExport,
  });
  assert.equal(report.skipped.length, 1);
  assert.equal(report.candidateOnly.length, 0);
});

test("does not reuse sources already consumed by exact or ambiguous matches", () => {
  const ledgerExport = [{ version: "1", name: "legacy", statements: ["SELECT 1;"] }];
  const report = buildTokenCandidateCrosswalk({
    exactAudit: {
      ...exactAudit([{ version: "1", name: "legacy", statementCount: 1, statementSha256: ["hash"] }]),
      matched: [{ source: "one.sql" }],
    },
    migrationFiles: [{ name: "one.sql", content: "SELECT 1;" }],
    ledgerExport,
  });
  assert.equal(report.candidateOnly.length, 0);
  assert.equal(report.unresolved.length, 1);
});

test("filename hints normalize source timestamps and punctuation without claiming provenance", () => {
  const hints = buildMigrationFilenameHints({
    unmatchedRows: [
      { version: "1", name: "20260908182730_finalize_permission_aware_rls" },
      { version: "2", name: "legacy_missing" },
      { version: "3", name: "20260908182730_finalize_permission_aware_rls" },
    ],
    migrationFiles: [
      { name: "20260908190000_finalize_permission_aware_rls.sql" },
      { name: "unrelated.sql" },
    ],
  });
  assert.equal(hints[0].status, "filename-hint-only");
  assert.equal(hints[0].candidateFiles[0], "20260908190000_finalize_permission_aware_rls.sql");
  assert.equal(hints[1].status, "no-filename-hint");
  assert.equal(hints[2].status, "filename-hint-only");
  assert.ok(hints.every((row) => row.status !== "verified"));
});

test("filename hints flag duplicate normalized source names as ambiguous", () => {
  const hints = buildMigrationFilenameHints({
    unmatchedRows: [{ version: "1", name: "legacy_name" }],
    migrationFiles: [
      { name: "20260101000000_legacy-name.sql" },
      { name: "20260102000000_legacy_name.sql" },
    ],
  });
  assert.equal(hints[0].status, "ambiguous-filename-hint");
  assert.equal(hints[0].candidateFiles.length, 2);
});

import test from "node:test";
import assert from "node:assert/strict";
import { buildHistoricalTokenCrosswalk } from "../historical-token-provenance.mjs";

function exactAudit(unmatched, extra = {}) {
  return {
    unmatched,
    matched: [],
    ambiguous: [],
    ledgerIntegrity: { duplicateVersions: [] },
    ...extra,
  };
}

test("finds a token-equivalent SQL blob in historical Git sources without promoting it to exact provenance", () => {
  const sql = "CREATE TABLE public.x (id uuid);";
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "legacy", statementSha256: ["ledger-hash"] }]),
    ledgerExport: [{ version: "1", name: "legacy", statements: [sql] }],
    migrationFiles: [{
      name: "supabase/migrations/20260101000000_create_x.sql",
      content: " create /* formatting-only comment */ table public.x ( id uuid ) ; ",
      contentSha256: "blob-content-hash",
      gitBlobIds: ["git-blob-1"],
    }],
  });

  assert.equal(report.candidateOnly.length, 1);
  assert.equal(report.candidateOnly[0].source, "supabase/migrations/20260101000000_create_x.sql");
  assert.equal(report.candidateOnly[0].status, "historical-token-candidate-only");
  assert.deepEqual(report.candidateOnly[0].gitBlobIds, ["git-blob-1"]);
  assert.equal(report.summary.historicalTokenCandidateOnly, 1);
  assert.match(report.limitations.join(" "), /does not prove deployment/);
});

test("keeps multiple historical token-equivalent blobs ambiguous", () => {
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "legacy", statementSha256: ["ledger-hash"] }]),
    ledgerExport: [{ version: "1", name: "legacy", statements: ["SELECT 1;"] }],
    migrationFiles: [
      { name: "one.sql", content: "select 1 ;", contentSha256: "blob-1", gitBlobIds: ["oid-1"] },
      { name: "two.sql", content: "SELECT /* comment */ 1;", contentSha256: "blob-2", gitBlobIds: ["oid-2"] },
    ],
  });

  assert.equal(report.ambiguous.length, 1);
  assert.equal(report.ambiguous[0].candidateFiles.length, 2);
  assert.equal(report.candidateOnly.length, 0);
});

test("marks one historical blob reused by multiple ledger rows as ambiguous", () => {
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit([
      { version: "1", name: "first", statementSha256: ["hash-1"] },
      { version: "2", name: "second", statementSha256: ["hash-2"] },
    ]),
    ledgerExport: [
      { version: "1", name: "first", statements: ["SELECT 1;"] },
      { version: "2", name: "second", statements: [" select 1 ;"] },
    ],
    migrationFiles: [{ name: "one.sql", content: "select 1;", contentSha256: "blob-1", gitBlobIds: ["oid-1"] }],
  });

  assert.equal(report.candidateOnly.length, 0);
  assert.equal(report.ambiguous.length, 2);
  assert.equal(report.summary.sourceReuseConflicts, 1);
});

test("skips ledger rows containing multiple exported statements", () => {
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "multi", statementSha256: ["a", "b"] }]),
    ledgerExport: [{ version: "1", name: "multi", statements: ["SELECT 1;", "SELECT 2;"] }],
    migrationFiles: [{ name: "one.sql", content: "SELECT 1; SELECT 2;" }],
  });

  assert.equal(report.skipped.length, 1);
  assert.equal(report.candidateOnly.length, 0);
});

test("does not propose token candidates for ledger rows already resolved by exact bytes", () => {
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit(
      [],
      { matched: [{ version: "1", name: "exact" }] },
    ),
    ledgerExport: [{ version: "1", name: "exact", statements: ["SELECT 1;"] }],
    migrationFiles: [{ name: "one.sql", content: "SELECT 1;" }],
  });

  assert.equal(report.candidateOnly.length, 0);
  assert.equal(report.unresolved.length, 0);
});

test("retains historical blob identity and source offsets for tokenization errors", () => {
  const report = buildHistoricalTokenCrosswalk({
    exactAudit: exactAudit([{ version: "1", name: "legacy", statementSha256: ["hash"] }]),
    ledgerExport: [{ version: "1", name: "legacy", statements: ["SELECT 1;"] }],
    migrationFiles: [{
      name: "old.sql",
      content: "SELECT 'unterminated",
      contentSha256: "historical-content-sha",
      gitBlobIds: ["historical-blob-id"],
    }],
  });

  assert.equal(report.sourceTokenizationErrors.length, 1);
  assert.equal(report.sourceTokenizationErrors[0].contentSha256, "historical-content-sha");
  assert.deepEqual(report.sourceTokenizationErrors[0].gitBlobIds, ["historical-blob-id"]);
  assert.equal(report.sourceTokenizationErrors[0].contentLength, 20);
  assert.equal(report.sourceTokenizationErrors[0].errorOffset, 7);
});

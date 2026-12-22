import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtemp, mkdir, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { runHistoricalMigrationProvenanceAudit } from "../audit-historical-migration-provenance.mjs";

async function createRepository(t) {
  const root = await mkdtemp(join(tmpdir(), "careflow-git-provenance-"));
  t.after(() => rm(root, { recursive: true, force: true }));
  const git = (...args) => execFileSync("git", args, { cwd: root, stdio: "ignore" });
  git("init", "-b", "main");
  git("config", "user.name", "CareFlow test");
  git("config", "user.email", "careflow-test@example.invalid");
  await mkdir(join(root, "supabase", "migrations"), { recursive: true });
  return { root, git };
}

async function writeLedger(_root, rows, t) {
  // Keep test input in its own temporary directory, completely separate from
  // the Git worktree, so the read-only assertion measures scanner side effects.
  const directory = await mkdtemp(join(tmpdir(), "careflow-ledger-fixture-"));
  const path = join(directory, "ledger.json");
  t.after(() => rm(directory, { recursive: true, force: true }));
  await writeFile(path, JSON.stringify(rows), "utf8");
  return path;
}

test("recovers byte-identical migration SQL from a reachable historical commit", async (t) => {
  const { root, git } = await createRepository(t);
  const source = join(root, "supabase", "migrations", "20260101000000_original.sql");
  const sql = "CREATE TABLE public.provenance_fixture (id uuid PRIMARY KEY);";
  await writeFile(source, sql, "utf8");
  git("add", ".");
  git("commit", "-m", "add migration source");
  const originalHead = execFileSync("git", ["rev-parse", "HEAD"], { cwd: root, encoding: "utf8" }).trim();

  await rm(source);
  git("add", "-A");
  git("commit", "-m", "remove historical migration file");
  const ledgerPath = await writeLedger(root, [{ version: "20260102000000", name: "historical_alias", statements: [sql] }], t);
  const report = await runHistoricalMigrationProvenanceAudit(root, ledgerPath);

  assert.equal(report.summary.currentExactMatches, 0);
  assert.equal(report.summary.historicallyRecoveredExactMatches, 1);
  assert.equal(report.recovered[0].source, "supabase/migrations/20260101000000_original.sql");
  assert.ok(report.recovered[0].gitBlobIds.length > 0);
  assert.equal(report.unresolved.length, 0);
  assert.equal(execFileSync("git", ["rev-parse", originalHead], { cwd: root, encoding: "utf8" }).trim(), originalHead);
  assert.equal(execFileSync("git", ["status", "--porcelain"], { cwd: root, encoding: "utf8" }).trim(), "");
});

test("keeps identical SQL in distinct historical paths ambiguous", async (t) => {
  const { root, git } = await createRepository(t);
  const sql = "SELECT 42;";
  await writeFile(join(root, "supabase", "migrations", "20260101000000_first.sql"), sql, "utf8");
  await writeFile(join(root, "supabase", "migrations", "20260101000001_second.sql"), sql, "utf8");
  git("add", ".");
  git("commit", "-m", "add duplicate migration candidates");
  await rm(join(root, "supabase", "migrations", "20260101000000_first.sql"));
  await rm(join(root, "supabase", "migrations", "20260101000001_second.sql"));
  git("add", "-A");
  git("commit", "-m", "remove duplicate migration candidates");
  const ledgerPath = await writeLedger(root, [{ version: "20260102000000", name: "duplicate", statements: [sql] }], t);

  const report = await runHistoricalMigrationProvenanceAudit(root, ledgerPath);
  assert.equal(report.summary.historicalAmbiguousMatches, 1);
  assert.equal(report.unresolved[0].reason, "multiple-historical-source-files-have-identical-content");
  assert.equal(report.unresolved[0].candidateFiles.length, 2);
  assert.equal(report.recovered.length, 0);
});

test("leaves non-matching ledger SQL unresolved without calling it unapplied", async (t) => {
  const { root, git } = await createRepository(t);
  await writeFile(join(root, "supabase", "migrations", "20260101000000_other.sql"), "SELECT 1;", "utf8");
  git("add", ".");
  git("commit", "-m", "add unrelated migration");
  const ledgerPath = await writeLedger(root, [{ version: "20260102000000", name: "unknown", statements: ["SELECT 2;"] }], t);

  const report = await runHistoricalMigrationProvenanceAudit(root, ledgerPath);
  assert.equal(report.summary.unresolvedRows, 1);
  assert.equal(report.unresolved[0].reason, "no-byte-identical-source-file");
  assert.match(report.limitations.join(" "), /does not prove a migration was unapplied/);
});

test("rejects a missing ledger path", async () => {
  await assert.rejects(() => runHistoricalMigrationProvenanceAudit(process.cwd()), /Pass --ledger/);
});

test("does not assign provenance to duplicate ledger version identifiers", async (t) => {
  const { root, git } = await createRepository(t);
  const sql = "SELECT 7;";
  await writeFile(join(root, "supabase", "migrations", "20260101000000_source.sql"), sql, "utf8");
  git("add", ".");
  git("commit", "-m", "add source migration");
  const ledgerPath = await writeLedger(root, [
    { version: "20260102000000", name: "first", statements: [sql] },
    { version: "20260102000000", name: "second", statements: [sql] },
  ], t);

  const report = await runHistoricalMigrationProvenanceAudit(root, ledgerPath);
  assert.equal(report.summary.unresolvedRows, 2);
  assert.ok(report.unresolved.every((row) => row.reason === "duplicate-ledger-version-requires-manual-crosswalk"));
  assert.equal(report.recovered.length, 0);
});


test("reports token-equivalent candidates from historical blobs separately from exact matches", async (t) => {
  const { root, git } = await createRepository(t);
  const source = join(root, "supabase", "migrations", "20260101000000_original.sql");
  const sourceSql = "CREATE TABLE public.token_fixture (id uuid PRIMARY KEY);";
  const ledgerSql = " create /* formatting-only difference */ table public.token_fixture ( id uuid primary key ) ;";
  await writeFile(source, sourceSql, "utf8");
  git("add", ".");
  git("commit", "-m", "add token-equivalent migration source");
  await rm(source);
  git("add", "-A");
  git("commit", "-m", "remove historical token source");
  const ledgerPath = await writeLedger(root, [{
    version: "20260102000000",
    name: "historical_token_alias",
    statements: [ledgerSql],
  }], t);

  const report = await runHistoricalMigrationProvenanceAudit(root, ledgerPath);
  assert.equal(report.summary.historicallyRecoveredExactMatches, 0);
  assert.equal(report.tokenCrosswalk.summary.historicalTokenCandidateOnly, 1);
  assert.equal(report.tokenCrosswalk.candidateOnly[0].source, "supabase/migrations/20260101000000_original.sql");
  assert.equal(report.tokenCrosswalk.candidateOnly[0].status, "historical-token-candidate-only");
  assert.equal(report.tokenCrosswalk.unresolved.length, 0);
  assert.equal(report.unresolved.length, 1);
  assert.equal(report.unresolved[0].reason, "no-byte-identical-source-file");
});

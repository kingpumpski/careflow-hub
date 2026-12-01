import test from "node:test";
import assert from "node:assert/strict";
import { tokenizeSql, compareSqlTokenStreams } from "../sql-token-provenance.mjs";

test("ignores whitespace, line comments and nested block comments", () => {
  const a = "CREATE TABLE public.x (id uuid);";
  const b = " create\n/* outer /* nested */ comment */ table public.x -- trailing\n(id uuid) ; ";
  assert.equal(compareSqlTokenStreams(a, b).equivalent, true);
});

test("folds unquoted SQL keywords and identifiers but preserves quoted identifiers", () => {
  assert.equal(compareSqlTokenStreams("SELECT Foo FROM Bar", "select foo from bar").equivalent, true);
  assert.equal(compareSqlTokenStreams('SELECT "Foo"', 'SELECT "foo"').equivalent, false);
});

test("preserves string literals including whitespace and escaped quotes", () => {
  assert.equal(compareSqlTokenStreams("SELECT 'a  b'", "SELECT 'a b'").equivalent, false);
  assert.equal(compareSqlTokenStreams("SELECT 'it''s ok'", "SELECT 'it''s ok'").equivalent, true);
});

test("preserves dollar-quoted function bodies exactly", () => {
  const a = "CREATE FUNCTION f() RETURNS void AS $$ BEGIN NULL; END $$ LANGUAGE plpgsql;";
  const b = "CREATE FUNCTION f() RETURNS void AS $body$ BEGIN NULL; END $body$ LANGUAGE plpgsql;";
  assert.equal(compareSqlTokenStreams(a, b).equivalent, false);
  assert.equal(tokenizeSql(a).some((token) => token.type === "dollar-string"), true);
});

test("does not merge distinct operators or punctuation", () => {
  assert.equal(compareSqlTokenStreams("SELECT a ->> 'x'", "SELECT a -> 'x'").equivalent, false);
  assert.equal(compareSqlTokenStreams("SELECT a::uuid", "SELECT a: :uuid").equivalent, false);
});

test("reports malformed comments and quoted values", () => {
  assert.throws(() => tokenizeSql("SELECT /* unfinished"), /Unterminated SQL block comment/);
  assert.throws(() => tokenizeSql("SELECT 'unfinished"), /Unterminated SQL quoted value/);
  assert.throws(() => tokenizeSql("SELECT $$unfinished"), /Unterminated SQL dollar-quoted value/);
});

test("returns stable candidate fingerprint and token count", () => {
  const result = compareSqlTokenStreams("SELECT 1;", " select 1 ; -- comment");
  assert.equal(result.equivalent, true);
  assert.equal(result.tokenCount, 3);
  assert.ok(result.fingerprint);
});
test("treats backslashes literally in standard-conforming strings", () => {
  assert.equal(tokenizeSql("SELECT 'a\\\\'").length, 2);
  assert.notEqual(compareSqlTokenStreams("SELECT 'a\\\\'", "SELECT 'a'").equivalent, true);
});

test("preserves maximal user-defined operator boundaries", () => {
  assert.equal(compareSqlTokenStreams("SELECT a @> b", "SELECT a @ > b").equivalent, false);
  assert.equal(compareSqlTokenStreams("SELECT a + + b", "SELECT a ++ b").equivalent, false);
});
test("preserves PostgreSQL escape-string literals", () => {
  const escaped = "SELECT E'a\\\\''b'";
  assert.equal(tokenizeSql(escaped).length, 2);
  assert.notEqual(compareSqlTokenStreams(escaped, "SELECT E'a'").equivalent, true);
});

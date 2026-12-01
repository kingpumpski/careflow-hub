const OPERATOR_CHARS = "~!@#%^&|" + String.fromCharCode(96) + "?+-*/<>=";

function readQuoted(sql, start, quote, backslashEscapes = false) {
  let i = start + 1;
  while (i < sql.length) {
    if (backslashEscapes && sql[i] === "\\" && i + 1 < sql.length) {
      i += 2;
      continue;
    }
    if (sql[i] === quote) {
      if (sql[i + 1] === quote) { i += 2; continue; }
      return i + 1;
    }
    i++;
  }
  throw new Error("Unterminated SQL quoted value at offset " + start + ".");
}

function readDollarQuoted(sql, start) {
  const match = sql.slice(start).match(/^\$[A-Za-z_][A-Za-z_0-9]*\$|^\$\$/);
  if (!match) return null;
  const delimiter = match[0];
  const end = sql.indexOf(delimiter, start + delimiter.length);
  if (end < 0) throw new Error("Unterminated SQL dollar-quoted value at offset " + start + ".");
  return end + delimiter.length;
}

/**
 * Lex SQL into comparison tokens. This is a deliberately limited lexical
 * comparator, not a PostgreSQL parser or semantic equivalence checker.
 */
export function tokenizeSql(sql) {
  if (typeof sql !== "string") throw new TypeError("SQL input must be a string.");
  const tokens = [];
  let i = 0;
  while (i < sql.length) {
    const ch = sql[i];
    if (/\s/.test(ch)) { i++; continue; }
    if (sql.startsWith("--", i)) {
      const end = sql.indexOf("\n", i + 2);
      i = end < 0 ? sql.length : end + 1;
      continue;
    }
    if (sql.startsWith("/*", i)) {
      const start = i;
      i += 2;
      let depth = 1;
      while (i < sql.length && depth > 0) {
        if (sql.startsWith("/*", i)) { depth++; i += 2; }
        else if (sql.startsWith("*/", i)) { depth--; i += 2; }
        else i++;
      }
      if (depth !== 0) throw new Error("Unterminated SQL block comment at offset " + start + ".");
      continue;
    }
    // E strings have backslash escapes; ordinary standard-conforming strings do not.
    if ((ch === "E" || ch === "e") && sql[i + 1] === "'") {
      const end = readQuoted(sql, i + 1, "'", true);
      tokens.push({ type: "escape-string", value: sql.slice(i, end) });
      i = end;
      continue;
    }
    if (sql.startsWith("::", i) || sql.startsWith(":=", i)) {
      tokens.push({ type: "operator", value: sql.slice(i, i + 2) });
      i += 2;
      continue;
    }
    if (ch === "'" || ch === '"') {
      const end = readQuoted(sql, i, ch);
      tokens.push({ type: ch === "'" ? "string" : "quoted-identifier", value: sql.slice(i, end) });
      i = end;
      continue;
    }
    if (ch === "$") {
      const end = readDollarQuoted(sql, i);
      if (end !== null) {
        tokens.push({ type: "dollar-string", value: sql.slice(i, end) });
        i = end;
        continue;
      }
    }
    if (/[A-Za-z_]/.test(ch)) {
      const match = sql.slice(i).match(/^[A-Za-z_][A-Za-z_0-9$]*/)[0];
      tokens.push({ type: "word", value: match.toLowerCase() });
      i += match.length;
      continue;
    }
    if (/[0-9]/.test(ch) || (ch === "." && /[0-9]/.test(sql[i + 1] ?? ""))) {
      const match = sql.slice(i).match(/^(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?/)[0];
      tokens.push({ type: "number", value: match });
      i += match.length;
      continue;
    }
    if (OPERATOR_CHARS.includes(ch)) {
      const start = i++;
      while (i < sql.length && OPERATOR_CHARS.includes(sql[i])) i++;
      tokens.push({ type: "operator", value: sql.slice(start, i) });
      continue;
    }
    tokens.push({ type: "punctuation", value: ch });
    i++;
  }
  return tokens;
}

export function compareSqlTokenStreams(left, right) {
  const leftTokens = tokenizeSql(left);
  const rightTokens = tokenizeSql(right);
  const leftFingerprint = JSON.stringify(leftTokens);
  const rightFingerprint = JSON.stringify(rightTokens);
  return {
    equivalent: leftFingerprint === rightFingerprint,
    tokenCount: leftTokens.length,
    fingerprint: leftFingerprint === rightFingerprint ? leftFingerprint : null,
  };
}

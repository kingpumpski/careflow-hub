import { createHash } from "node:crypto";
import { tokenizeSql } from "./sql-token-provenance.mjs";

function sha256(value) {
  return createHash("sha256").update(value, "utf8").digest("hex");
}

function readLedgerRows(value) {
  const rows = Array.isArray(value) ? value : value?.rows;
  if (!Array.isArray(rows)) throw new Error("Ledger export must be a JSON array or an object with a rows array.");
  return rows;
}

/**
 * Produces filename-only hints for ledger rows not matched by exact bytes.
 * These hints are navigation aids only; they are not SQL/content provenance.
 */
export function buildMigrationFilenameHints({ unmatchedRows, migrationFiles }) {
  const normalize = (value) => value
    .replace(/\.sql$/i, "")
    .replace(/^\d{14}_?/, "")
    .toLowerCase()
    .replace(/[^a-z0-9]/g, "");
  return unmatchedRows.map((row) => {
    const key = normalize(row.name);
    const candidates = migrationFiles
      .filter((file) => file.name.endsWith(".sql") && normalize(file.name) === key)
      .map((file) => file.name)
      .sort();
    return {
      version: row.version,
      name: row.name,
      candidateFiles: candidates,
      status: candidates.length === 1 ? "filename-hint-only"
        : candidates.length > 1 ? "ambiguous-filename-hint" : "no-filename-hint",
    };
  });
}

/**
 * Adds conservative token-equivalence candidates to an exact-byte audit.
 * Candidate matches are never promoted to verified provenance.
 */
export function buildTokenCandidateCrosswalk({ exactAudit, migrationFiles, ledgerExport }) {
  if (!exactAudit || !Array.isArray(exactAudit.unmatched) || !Array.isArray(exactAudit.matched)) {
    throw new TypeError("A completed exact-byte migration audit is required.");
  }

  const ledgerRows = readLedgerRows(ledgerExport);
  const filenameHints = buildMigrationFilenameHints({ unmatchedRows: exactAudit.unmatched, migrationFiles });
  const rowByKey = new Map(ledgerRows.map((row) => [`${row.version}\0${row.name}`, row]));
  const exactSourceNames = new Set([
    ...exactAudit.matched.map((row) => row.source),
    ...exactAudit.ambiguous.flatMap((row) => row.candidateFiles ?? []),
  ]);

  const tokenizedSources = [];
  const sourceErrors = [];
  for (const file of migrationFiles.filter((item) => item.name.endsWith(".sql"))) {
    if (exactSourceNames.has(file.name)) continue;
    try {
      const tokens = tokenizeSql(file.content);
      tokenizedSources.push({ name: file.name, fingerprint: JSON.stringify(tokens), tokenCount: tokens.length });
    } catch (error) {
      sourceErrors.push({ source: file.name, reason: error instanceof Error ? error.message : String(error) });
    }
  }

  const proposed = [];
  const ambiguous = [];
  const unresolved = [];
  const skipped = [];

  for (const exactRow of exactAudit.unmatched) {
    const row = rowByKey.get(`${exactRow.version}\0${exactRow.name}`);
    if (!row) {
      unresolved.push({ ...exactRow, reason: "ledger-row-not-found-in-export" });
      continue;
    }
    if (!Array.isArray(row.statements) || row.statements.length !== 1 || typeof row.statements[0] !== "string") {
      skipped.push({ version: row.version, name: row.name, reason: "requires-exactly-one-exported-statement" });
      continue;
    }

    let fingerprint;
    try {
      fingerprint = JSON.stringify(tokenizeSql(row.statements[0]));
    } catch (error) {
      unresolved.push({
        version: row.version,
        name: row.name,
        statementSha256: exactRow.statementSha256,
        reason: "ledger-sql-tokenization-failed",
        detail: error instanceof Error ? error.message : String(error),
      });
      continue;
    }

    const candidates = tokenizedSources
      .filter((source) => source.fingerprint === fingerprint)
      .map((source) => ({ source: source.name, tokenCount: source.tokenCount }));
    const evidence = {
      version: row.version,
      name: row.name,
      statementSha256: exactRow.statementSha256,
      tokenFingerprintSha256: sha256(fingerprint),
      tokenCount: tokenizeSql(row.statements[0]).length,
      candidateFiles: candidates,
    };

    if (candidates.length === 0) {
      unresolved.push({ ...evidence, reason: "no-token-equivalent-source-file" });
    } else if (candidates.length > 1) {
      ambiguous.push({ ...evidence, reason: "multiple-token-equivalent-source-files" });
    } else {
      proposed.push({ ...evidence, source: candidates[0].source, status: "candidate-only" });
    }
  }

  const candidateSourceCounts = new Map();
  for (const row of proposed) candidateSourceCounts.set(row.source, (candidateSourceCounts.get(row.source) ?? 0) + 1);
  const sourceReuseConflicts = [...candidateSourceCounts.entries()]
    .filter(([, count]) => count > 1)
    .map(([source, rowCount]) => ({ source, rowCount }));

  const conflictedSources = new Set(sourceReuseConflicts.map((item) => item.source));
  const candidateOnly = [];
  for (const row of proposed) {
    if (conflictedSources.has(row.source)) {
      ambiguous.push({ ...row, status: "ambiguous-source-reuse", reason: "multiple-ledger-rows-share-one-source-candidate" });
    } else {
      candidateOnly.push(row);
    }
  }

  return {
    method: "candidate-only-token-equivalence-after-exact-byte-audit",
    evidence: {
      ledgerExportSha256: exactAudit.evidence?.ledgerExportSha256 ?? null,
      exactAuditMethod: exactAudit.method,
    },
    summary: {
      ledgerRows: exactAudit.summary.ledgerRows,
      exactByteMatches: exactAudit.summary.exactContentMatches,
      tokenCandidateOnly: candidateOnly.length,
      ambiguousTokenCandidates: ambiguous.length,
      unresolvedAfterTokenComparison: unresolved.length,
      skippedRows: skipped.length,
      sourceTokenizationErrors: sourceErrors.length,
      sourceReuseConflicts: sourceReuseConflicts.length,
      filenameHintOnly: filenameHints.filter((row) => row.status === "filename-hint-only").length,
      ambiguousFilenameHints: filenameHints.filter((row) => row.status === "ambiguous-filename-hint").length,
      rowsWithoutFilenameHints: filenameHints.filter((row) => row.status === "no-filename-hint").length,
    },
    exactMatches: exactAudit.matched,
    filenameHints,
    candidateOnly,
    ambiguous,
    unresolved,
    skipped,
    sourceReuseConflicts,
    sourceTokenizationErrors: sourceErrors,
    limitations: [
      "Token equivalence ignores selected lexical differences only; it is not PostgreSQL parsing or semantic equivalence.",
      "A candidate is not verified provenance and must be reviewed against Git history, deployment artifacts, and live catalog evidence.",
      "No candidate may be used to mark a migration applied, repair the migration ledger, or authorize replay.",
      "Rows with multiple exported statements are skipped because statement boundaries cannot safely be reconstructed.",
      "A source candidate shared by multiple ledger rows is marked ambiguous rather than assigned.",
      "This report does not establish whether a migration's effects remain present in the live database.",
    ],
  };
}

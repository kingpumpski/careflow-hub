import { createHash } from "node:crypto";
import { tokenizeSql } from "./sql-token-provenance.mjs";

function sha256(value) {
  return createHash("sha256").update(value, "utf8").digest("hex");
}

function ledgerRows(value) {
  const rows = Array.isArray(value) ? value : value?.rows;
  if (!Array.isArray(rows)) throw new Error("Ledger export must be a JSON array or an object with a rows array.");
  return rows;
}

function rowKey(row) {
  return String(row.version) + "\0" + String(row.name);
}

/**
 * Builds token-equivalence candidates from migration blobs already found in
 * reachable Git history. Candidates are evidence leads, never verified
 * deployment provenance.
 */
export function buildHistoricalTokenCrosswalk({ exactAudit, migrationFiles, ledgerExport }) {
  if (!exactAudit || !Array.isArray(exactAudit.unmatched)) {
    throw new TypeError("A completed historical exact-byte audit is required.");
  }

  const rows = ledgerRows(ledgerExport);
  const rowByKey = new Map(rows.map((row) => [rowKey(row), row]));
  const duplicateVersions = new Set(
    (exactAudit.ledgerIntegrity?.duplicateVersions ?? []).map((item) => item.version),
  );
  const exactAmbiguous = new Set((exactAudit.ambiguous ?? []).map(rowKey));
  const sources = [];
  const sourceErrors = [];

  for (const file of migrationFiles) {
    try {
      const tokens = tokenizeSql(file.content);
      sources.push({
        source: file.name,
        contentSha256: file.contentSha256 ?? sha256(file.content),
        gitBlobIds: file.gitBlobIds ?? [],
        fingerprint: JSON.stringify(tokens),
        tokenCount: tokens.length,
      });
    } catch (error) {
      const reason = error instanceof Error ? error.message : String(error);
      const offsetMatch = reason.match(/\boffset\s+(\d+)/i);
      sourceErrors.push({
        source: file.name,
        contentSha256: file.contentSha256 ?? sha256(file.content),
        gitBlobIds: file.gitBlobIds ?? [],
        contentLength: file.content.length,
        errorOffset: offsetMatch ? Number(offsetMatch[1]) : null,
        reason,
      });
    }
  }

  const candidateOnly = [];
  const ambiguous = [];
  const unresolved = [];
  const skipped = [];
  const proposed = [];

  for (const exactRow of exactAudit.unmatched) {
    const key = rowKey(exactRow);
    const row = rowByKey.get(key);
    if (!row) {
      unresolved.push({ ...exactRow, reason: "ledger-row-not-found-in-export" });
      continue;
    }
    if (duplicateVersions.has(row.version)) {
      unresolved.push({
        version: row.version,
        name: row.name,
        reason: "duplicate-ledger-version-requires-manual-crosswalk",
      });
      continue;
    }
    if (exactAmbiguous.has(key)) {
      unresolved.push({
        version: row.version,
        name: row.name,
        reason: "exact-byte-source-is-ambiguous",
      });
      continue;
    }
    if (!Array.isArray(row.statements) || row.statements.length !== 1 || typeof row.statements[0] !== "string") {
      skipped.push({
        version: row.version,
        name: row.name,
        reason: "requires-exactly-one-exported-statement",
      });
      continue;
    }

    let tokens;
    try {
      tokens = tokenizeSql(row.statements[0]);
    } catch (error) {
      unresolved.push({
        version: row.version,
        name: row.name,
        reason: "ledger-sql-tokenization-failed",
        detail: error instanceof Error ? error.message : String(error),
      });
      continue;
    }

    const fingerprint = JSON.stringify(tokens);
    const matches = sources
      .filter((source) => source.fingerprint === fingerprint)
      .map(({ source, contentSha256, gitBlobIds, tokenCount }) => ({
        source,
        contentSha256,
        gitBlobIds,
        tokenCount,
      }));
    const evidence = {
      version: row.version,
      name: row.name,
      statementSha256: exactRow.statementSha256 ?? [],
      tokenFingerprintSha256: sha256(fingerprint),
      tokenCount: tokens.length,
      candidateFiles: matches,
    };

    if (matches.length === 0) {
      unresolved.push({ ...evidence, reason: "no-token-equivalent-source-in-reachable-git-history" });
    } else if (matches.length > 1) {
      ambiguous.push({ ...evidence, reason: "multiple-historical-token-equivalent-source-blobs" });
    } else {
      proposed.push({
        ...evidence,
        source: matches[0].source,
        sourceContentSha256: matches[0].contentSha256,
        gitBlobIds: matches[0].gitBlobIds,
        status: "historical-token-candidate-only",
      });
    }
  }

  const sourceUse = new Map();
  for (const row of proposed) {
    const key = row.source + "\0" + row.sourceContentSha256;
    sourceUse.set(key, (sourceUse.get(key) ?? 0) + 1);
  }
  const reused = new Set([...sourceUse.entries()].filter(([, count]) => count > 1).map(([key]) => key));
  for (const row of proposed) {
    const key = row.source + "\0" + row.sourceContentSha256;
    if (reused.has(key)) {
      ambiguous.push({
        ...row,
        status: "ambiguous-source-reuse",
        reason: "multiple-ledger-rows-share-one-historical-source-blob",
      });
    } else {
      candidateOnly.push(row);
    }
  }

  return {
    method: "candidate-only-token-equivalence-across-reachable-git-migration-blobs",
    summary: {
      ledgerRows: rows.length,
      historicalTokenCandidateOnly: candidateOnly.length,
      ambiguousHistoricalTokenCandidates: ambiguous.length,
      unresolvedAfterHistoricalTokenComparison: unresolved.length,
      skippedRows: skipped.length,
      sourceTokenizationErrors: sourceErrors.length,
      sourceReuseConflicts: reused.size,
    },
    candidateOnly,
    ambiguous,
    unresolved,
    skipped,
    sourceTokenizationErrors: sourceErrors,
    limitations: [
      "Token equivalence ignores selected lexical differences only; it is not PostgreSQL parsing or semantic equivalence.",
      "A token candidate proves only that a token-equivalent SQL blob exists in reachable Git history; it does not prove deployment or continuing database effects.",
      "The scan covers only refs and Git objects present in the local clone. Fetch remote branches and tags before relying on its coverage.",
      "Multiple token-equivalent historical blobs remain ambiguous, including distinct versions of the same path.",
      "No candidate may be used to mark a migration applied, repair the migration ledger, or authorize replay.",
      "Rows with multiple exported statements are skipped because statement boundaries cannot safely be reconstructed.",
    ],
  };
}

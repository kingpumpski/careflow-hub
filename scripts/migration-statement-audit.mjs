import { createHash } from "node:crypto";

function sha256(value) {
  return createHash("sha256").update(value, "utf8").digest("hex");
}

function validateLedgerRows(value) {
  const rows = Array.isArray(value) ? value : value?.rows;
  if (!Array.isArray(rows)) throw new Error("Ledger export must be a JSON array or an object with a rows array.");
  return rows.map((row, index) => {
    if (!row || typeof row !== "object" || typeof row.version !== "string" || typeof row.name !== "string") {
      throw new Error(`Ledger row ${index + 1} must contain string version and name fields.`);
    }
    const statements = Array.isArray(row.statements)
      ? row.statements
      : typeof row.statements === "string" ? [row.statements] : [];
    if (statements.some((statement) => typeof statement !== "string")) {
      throw new Error(`Ledger row ${row.version} contains a non-string SQL statement.`);
    }
    return { version: row.version, name: row.name, statements };
  });
}

/**
 * Match repository migration files to exported production ledger SQL using
 * byte-for-byte UTF-8 content hashes. No whitespace normalization or SQL
 * canonicalization is performed: transformed SQL is not provenance proof.
 */
export function auditMigrationStatements({ migrationFiles, ledgerExport, ledgerExportSha256 = null }) {
  const ledgerRows = validateLedgerRows(ledgerExport);
  const versionCounts = new Map();
  for (const row of ledgerRows) versionCounts.set(row.version, (versionCounts.get(row.version) ?? 0) + 1);
  const duplicateVersions = [...versionCounts.entries()]
    .filter(([, count]) => count > 1)
    .map(([version, rowCount]) => ({ version, rowCount }))
    .sort((a, b) => a.version.localeCompare(b.version));

  const sources = migrationFiles
    .filter((file) => file.name.endsWith(".sql"))
    .map((file) => ({ name: file.name, sha256: sha256(file.content) }))
    .sort((a, b) => a.name.localeCompare(b.name));

  // Timestamp collisions are source-tree integrity findings: distinct files
  // sharing one migration version can collide in CLI ordering/ledger identity.
  // Report them without renaming, merging, or inferring deployment history.
  const timestampGroups = new Map();
  for (const source of sources) {
    const match = /^(\\d{14})_(.+)\\.sql$/.exec(source.name);
    if (!match) continue;
    const group = timestampGroups.get(match[1]) ?? [];
    group.push(source.name);
    timestampGroups.set(match[1], group);
  }
  const duplicateSourceTimestamps = [...timestampGroups.entries()]
    .filter(([, names]) => names.length > 1)
    .map(([version, names]) => ({ version, sourceFiles: names.sort() }))
    .sort((a, b) => a.version.localeCompare(b.version));

  const sourceByHash = new Map();
  for (const source of sources) {
    const candidates = sourceByHash.get(source.sha256) ?? [];
    candidates.push(source.name);
    sourceByHash.set(source.sha256, candidates);
  }

  const matched = [];
  const ambiguous = [];
  const unmatched = [];
  const matchedSourceNames = new Set();

  for (const row of ledgerRows) {
    const statementHashes = row.statements.map(sha256);
    const candidates = row.statements.length === 1
      ? sourceByHash.get(statementHashes[0]) ?? []
      : [];
    const evidence = {
      version: row.version,
      name: row.name,
      statementCount: row.statements.length,
      statementSha256: statementHashes,
    };

    if (candidates.length === 1) {
      matched.push({ ...evidence, source: candidates[0], match: "exact-byte-content" });
      matchedSourceNames.add(candidates[0]);
    } else if (candidates.length > 1) {
      ambiguous.push({ ...evidence, candidateFiles: [...candidates] });
    } else {
      unmatched.push({
        ...evidence,
        reason: row.statements.length === 0
          ? "no-statement-content-exported"
          : row.statements.length > 1
            ? "multiple-recorded-statements-not-compared-as-one-file"
            : "no-byte-identical-source-file",
      });
    }
  }

  return {
    method: "sha256-exact-utf8-bytes-no-normalization",
    evidence: { ledgerExportSha256 },
    ledgerIntegrity: { duplicateVersions },
    sourceIntegrity: { duplicateTimestamps: duplicateSourceTimestamps },
    summary: {
      ledgerRows: ledgerRows.length,
      sourceFiles: sources.length,
      exactContentMatches: matched.length,
      ambiguousContentMatches: ambiguous.length,
      ledgerRowsWithoutExactContentMatch: unmatched.length,
      sourceFilesWithoutExactContentMatch: sources.filter((source) => !matchedSourceNames.has(source.name)).length,
      duplicateLedgerVersions: duplicateVersions.length,
      duplicateSourceTimestamps: duplicateSourceTimestamps.length,
    },
    matched,
    ambiguous,
    unmatched,
    unmatchedSourceFiles: sources.filter((source) => !matchedSourceNames.has(source.name)),
    limitations: [
      "A non-match does not prove that a migration was not applied; deployed SQL may have been transformed, split, renamed, or sourced from an unavailable historical revision.",
      "A match proves byte-identical content only, not that the migration is safe to replay or that its effects remain present.",
      "Rows with multiple recorded statements are not reconstructed or concatenated because statement boundaries and original file bytes cannot be inferred safely.",
      "Duplicate ledger versions and duplicate source timestamps are reported as integrity exceptions and require human review; this tool does not repair, rename, merge, or reorder them.",
      "This report is evidence for human review only and never authorizes migration repair, production DDL, or deployment.",
    ],
  };
}

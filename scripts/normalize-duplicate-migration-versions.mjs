import { readdir, rename } from "node:fs/promises";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const SOURCE_ORDER = new Map([
  ["20260907140000", ["preauth_atomic_hardening.sql", "preauth_versions_workflow_hardening.sql"]],
  ["20260907144000", ["preauth_document_integrity.sql", "preauth_document_lifecycle.sql"]],
  ["20260907145000", ["preauth_audit_events.sql", "preauth_workflow_transitions.sql"]],
]);

function compareSourceNames(version, left, right) {
  const order = SOURCE_ORDER.get(version);
  if (!order) return left.localeCompare(right);
  const leftName = left.slice(15);
  const rightName = right.slice(15);
  const leftRank = order.indexOf(leftName);
  const rightRank = order.indexOf(rightName);
  if (leftRank >= 0 || rightRank >= 0) {
    if (leftRank < 0) return 1;
    if (rightRank < 0) return -1;
    if (leftRank !== rightRank) return leftRank - rightRank;
  }
  return left.localeCompare(right);
}

/**
 * Rename duplicate timestamp siblings only inside a disposable migration copy.
 * The first migration keeps its historical version; later siblings receive the
 * next unused numeric versions. The source files and hosted ledgers are untouched.
 */
export async function normalizeDuplicateMigrationVersions(directory) {
  const names = (await readdir(directory)).filter((name) => name.endsWith(".sql"));
  const groups = new Map();
  for (const name of names) {
    const match = name.match(/^(\d{14})_(.+)$/);
    if (!match) continue;
    const group = groups.get(match[1]) ?? [];
    group.push(name);
    groups.set(match[1], group);
  }

  const used = new Set([...groups.keys()].map(Number));
  const mapping = [];
  for (const [version, siblings] of [...groups.entries()].sort(([a], [b]) => a.localeCompare(b))) {
    if (siblings.length < 2) continue;
    siblings.sort((a, b) => compareSourceNames(version, a, b));
    let nextVersion = Number(version) + 1;
    for (const name of siblings.slice(1)) {
      while (used.has(nextVersion)) nextVersion += 1;
      const target = `${String(nextVersion).padStart(14, "0")}_${name.slice(15)}`;
      const targetPath = join(directory, target);
      if (names.includes(target) || mapping.some((item) => item.to === target)) {
        throw new Error(`Refusing to overwrite migration: ${target}`);
      }
      await rename(join(directory, name), targetPath);
      mapping.push({ from: name, to: target });
      used.add(nextVersion);
      nextVersion += 1;
    }
  }
  return mapping;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const directory = process.argv[2] ?? "supabase/migrations";
    const mapping = await normalizeDuplicateMigrationVersions(directory);
    for (const item of mapping) console.log(`TEST-ONLY VERSION MAP: ${item.from} -> ${item.to}`);
    if (mapping.length === 0) console.log("No duplicate migration versions found.");
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
}

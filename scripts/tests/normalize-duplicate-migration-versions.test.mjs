import test from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, mkdir, readdir, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { normalizeDuplicateMigrationVersions } from "../normalize-duplicate-migration-versions.mjs";

test("duplicate document migrations replay integrity before lifecycle", async () => {
  const root = await mkdtemp(join(tmpdir(), "careflow-migration-order-"));
  const directory = join(root, "migrations");
  await mkdir(directory);
  try {
    const names = [
      "20260907144000_preauth_document_integrity.sql",
      "20260907144000_preauth_document_lifecycle.sql",
      "20260907144001_reserved_existing_version.sql",
      "20260907145000_preauth_audit_events.sql",
      "20260907145000_preauth_workflow_transitions.sql",
    ];
    for (const name of names) await writeFile(join(directory, name), `-- ${name}\n`);
    const mapping = await normalizeDuplicateMigrationVersions(directory);
    assert.deepEqual(mapping, [
      { from: "20260907144000_preauth_document_lifecycle.sql", to: "20260907144002_preauth_document_lifecycle.sql" },
      { from: "20260907145000_preauth_workflow_transitions.sql", to: "20260907145001_preauth_workflow_transitions.sql" },
    ]);
    const finalNames = await readdir(directory);
    assert.ok(finalNames.includes("20260907144000_preauth_document_integrity.sql"));
    assert.ok(finalNames.includes("20260907144002_preauth_document_lifecycle.sql"));
    assert.ok(finalNames.includes("20260907144001_reserved_existing_version.sql"));
    assert.ok(finalNames.includes("20260907145000_preauth_audit_events.sql"));
    assert.ok(finalNames.includes("20260907145001_preauth_workflow_transitions.sql"));
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test("normalization does not overwrite an existing migration filename", async () => {
  const root = await mkdtemp(join(tmpdir(), "careflow-migration-collision-"));
  try {
    await writeFile(join(root, "20260907144000_preauth_document_integrity.sql"), "-- first");
    await writeFile(join(root, "20260907144000_preauth_document_lifecycle.sql"), "-- second");
    await writeFile(join(root, "20260907144001_preauth_document_lifecycle.sql"), "-- reserved");
    const mapping = await normalizeDuplicateMigrationVersions(root);
    assert.deepEqual(mapping, [
      { from: "20260907144000_preauth_document_lifecycle.sql", to: "20260907144002_preauth_document_lifecycle.sql" },
    ]);
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";

const script = fileURLToPath(new URL("./seed-firestore.mjs", import.meta.url));
const seed = JSON.parse(await readFile(new URL("./firestore-seed.json", import.meta.url), "utf8"));
const documents = new Map(seed.documents.map((document) => [document.path, document.data]));

// A dry run validates the data and returns before any network request.
function seedWith(environment) {
    return spawnSync(process.execPath, [script], {
        encoding: "utf8",
        env: { PATH: process.env.PATH, SEED_DRY_RUN: "1", ...environment },
    });
}

test("accepts the demo project on a local emulator", () => {
    assert.equal(seedWith({}).status, 0);
});

for (const projectId of ["dedications-staging", "dedications-production", "demo-another"]) {
    test(`refuses the project ${projectId}`, () => {
        const result = seedWith({ FIREBASE_PROJECT_ID: projectId });
        assert.notEqual(result.status, 0);
        assert.match(result.stderr, /Refusing to use a project other than/);
    });
}

test("refuses a remote Firestore host", () => {
    const result = seedWith({ FIRESTORE_EMULATOR_HOST: "firestore.googleapis.com:443" });
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /Refusing to seed non-local Firestore host/);
});

test("seeds the two demo applications with their languages", () => {
    assert.deepEqual(documents.get("apps/demo-prayers").supportedLanguages, ["en", "he"]);
    assert.deepEqual(documents.get("apps/hebrew-community").supportedLanguages, ["he"]);
});

const childrenOf = (path) => [...documents].filter(([key]) => key.startsWith(`${path}/`) && !key.slice(path.length + 1).includes("/"));

test("keeps counters, languages, types and public copies consistent", () => {
    const references = new Map();
    for (const [path, application] of childrenOf("apps")) {
        const appId = path.split("/")[1];
        const records = childrenOf(`${path}/dedications`);
        assert.equal(application.dedicationCount, records.length, appId);
        assert.equal(documents.get(`bundleIdentifiers/${application.bundleIdentifier.toLowerCase()}`).appId, appId);

        const gate = documents.get(`publishedApps/${appId}`);
        for (const field of ["supportedLanguages", "defaultLanguage", "presentation"]) {
            assert.deepEqual(gate[field], application[field], `${appId} ${field}`);
        }

        for (const [key, record] of records) {
            assert.deepEqual(Object.keys(record.draft.translations).sort(), [...application.supportedLanguages].sort(), key);
            for (const typeId of new Set([record.draft.typeId, record.published.typeId])) {
                references.set(typeId, (references.get(typeId) ?? 0) + 1);
            }
            const published = documents.get(`publishedApps/${key.slice("apps/".length)}`);
            assert.deepEqual(published, {
                schemaVersion: 2,
                ...record.published,
                sortOrder: record.sortOrder,
                publishedAt: published.publishedAt,
            }, key);
        }
    }

    for (const [path, type] of childrenOf("dedicationTypes")) {
        const typeId = path.split("/")[1];
        assert.equal(type.referenceCount, references.get(typeId) ?? 0, typeId);
        const published = documents.get(`publishedDedicationTypes/${typeId}`);
        assert.deepEqual(published, { schemaVersion: 2, localizedTitles: type.localizedTitles, sortOrder: type.sortOrder }, typeId);
    }
});

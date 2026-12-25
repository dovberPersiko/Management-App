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

test("keeps counters, languages, types and public copies consistent", () => {
    for (const [path, application] of documents) {
        if (!/^apps\/[^/]+$/.test(path)) continue;
        const appId = path.split("/")[1];
        const dedications = [...documents].filter(([key]) => key.startsWith(`${path}/dedications/`));
        const active = dedications.filter(([, data]) => data.isActive);
        assert.equal(application.activeDedicationCount, active.length, appId);
        assert.equal(
            application.featuredDedicationCount,
            active.filter(([, data]) => data.isFeatured).length,
            appId,
        );
        assert.ok(documents.has(`publishedApps/${appId}`), appId);

        for (const [key, data] of dedications) {
            assert.deepEqual(
                Object.keys(data.translations).sort(),
                [...application.supportedLanguages].sort(),
                key,
            );
            const published = documents.get(`publishedApps/${key.slice("apps/".length)}`);
            assert.deepEqual(published.translations, data.translations, key);
            assert.deepEqual(
                published.typeTitles,
                documents.get(`dedicationTypes/${data.typeId}`).localizedTitles,
                key,
            );
        }
    }
});

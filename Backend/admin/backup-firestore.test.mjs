import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { demoProjectId } from "../demo-project.mjs";

const script = fileURLToPath(new URL("./backup-firestore.mjs", import.meta.url));
const seedScript = fileURLToPath(new URL("../seed/seed-firestore.mjs", import.meta.url));
const clearURL = `http://127.0.0.1:8080/emulator/v1/projects/${demoProjectId}/databases/(default)/documents`;

function run(path, ...parameters) {
    return spawnSync(process.execPath, [path, ...parameters], {
        encoding: "utf8",
        env: { PATH: process.env.PATH },
    });
}

const manage = (command, file) =>
    run(script, command, "--project", demoProjectId, "--emulator", "--file", file);

const clear = () => fetch(clearURL, { method: "DELETE" });

test("a restored backup holds everything but the administrator grants", async (context) => {
    const folder = await mkdtemp(join(tmpdir(), "dedications-backup-"));
    context.after(() => rm(folder, { recursive: true, force: true }));
    const first = join(folder, "first.json");
    const second = join(folder, "second.json");
    assert.equal(run(seedScript).status, 0);

    assert.equal(manage("backup", first).status, 0);
    // A second backup to the same file is refused, and so is restoring over data.
    assert.notEqual(manage("backup", first).status, 0);
    assert.match(manage("restore", first).stderr, /not empty/);

    await clear();
    const restored = manage("restore", first);
    assert.equal(restored.status, 0, restored.stderr);
    assert.equal(manage("backup", second).status, 0);

    const before = JSON.parse(await readFile(first, "utf8")).documents;
    const after = JSON.parse(await readFile(second, "utf8")).documents;
    const seed = JSON.parse(await readFile(new URL("../seed/firestore-seed.json", import.meta.url), "utf8"));
    assert.deepEqual(before.map(({ path }) => path), seed.documents.map(({ path }) => path).sort((a, b) => a.localeCompare(b)));
    assert.ok(before.some(({ path }) => path.startsWith("admins/")));
    assert.deepEqual(after, before.filter(({ path }) => !path.startsWith("admins/")));
    await clear();
});

test("a live project is not touched without its ID repeated", () => {
    const result = run(script, "backup", "--project", "some-live-project", "--file", "unused.json");

    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /--confirm some-live-project/);
});

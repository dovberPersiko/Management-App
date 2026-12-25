import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const rulesTests = fileURLToPath(new URL("./firestore.rules.test.mjs", import.meta.url));

test("the rules tests refuse any project but the demo project", () => {
    const result = spawnSync(process.execPath, [rulesTests], {
        encoding: "utf8",
        env: { PATH: process.env.PATH, GCLOUD_PROJECT: "dedications-staging" },
    });
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /Refusing to use a project other than/);
});

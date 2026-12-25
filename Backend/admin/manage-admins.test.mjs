import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { demoProjectId } from "../demo-project.mjs";

const script = fileURLToPath(new URL("./manage-admins.mjs", import.meta.url));
const auth = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";
const documents = `http://127.0.0.1:8080/v1/projects/${demoProjectId}/databases/(default)/documents`;
const password = "local-test-password";

function run(...parameters) {
    return spawnSync(process.execPath, [script, ...parameters], {
        encoding: "utf8",
        env: { PATH: process.env.PATH },
    });
}

const manage = (command, email, ...options) =>
    run(command, "--project", demoProjectId, "--emulator", "--email", email, ...options);

async function account(action, email) {
    const response = await fetch(`${auth}/accounts:${action}?key=demo-api-key`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ email, password, returnSecureToken: true }),
    });
    return response.json();
}

// Creates an account the way the Firebase console does: without signing it in.
async function createAsOwner(email) {
    const response = await fetch(`${auth}/projects/${demoProjectId}/accounts`, {
        method: "POST",
        headers: { authorization: "Bearer owner", "content-type": "application/json" },
        body: JSON.stringify({ email, password }),
    });
    return response.json();
}

async function grantOf(userId) {
    const response = await fetch(`${documents}/admins/${userId}`, {
        headers: { authorization: "Bearer owner" },
    });
    return response.ok ? (await response.json()).fields : null;
}

const uniqueEmail = () => `admin-${Date.now()}-${Math.random().toString(16).slice(2)}@example.com`;

test("grants, revokes and grants again, keeping the creation time", async () => {
    const email = uniqueEmail();
    const { localId } = await createAsOwner(email);

    const granted = manage("grant", email);
    assert.equal(granted.status, 0, granted.stderr);
    const first = await grantOf(localId);
    assert.equal(first.role.stringValue, "administrator");
    assert.equal(first.isActive.booleanValue, true);
    assert.ok(first.createdAt.timestampValue);

    const revoked = manage("revoke", email);
    assert.equal(revoked.status, 0, revoked.stderr);
    const second = await grantOf(localId);
    assert.equal(second.isActive.booleanValue, false);
    assert.equal(second.createdAt.timestampValue, first.createdAt.timestampValue);

    assert.equal(manage("grant", email).status, 0);
    const third = await grantOf(localId);
    assert.equal(third.isActive.booleanValue, true);
    assert.equal(third.createdAt.timestampValue, first.createdAt.timestampValue);

    const listed = run("list", "--project", demoProjectId, "--emulator");
    assert.match(listed.stdout, new RegExp(`active\\t${email}\\t${localId}`));
});

test("revoking with --disable also stops the account from signing in", async () => {
    const email = uniqueEmail();
    const { localId } = await createAsOwner(email);
    assert.equal(manage("grant", email).status, 0);

    const revoked = manage("revoke", email, "--disable");

    assert.equal(revoked.status, 0, revoked.stderr);
    assert.equal((await grantOf(localId)).isActive.booleanValue, false);
    assert.equal((await account("signInWithPassword", email)).error.message, "USER_DISABLED");
});

test("an account that signed itself up is not trusted by default", async () => {
    const email = uniqueEmail();
    const { localId } = await account("signUp", email);

    const refused = manage("grant", email);
    assert.notEqual(refused.status, 0);
    assert.match(refused.stderr, /has already signed in/);
    assert.equal(await grantOf(localId), null);

    const allowed = manage("grant", email, "--allow-used-account");
    assert.equal(allowed.status, 0, allowed.stderr);
    assert.equal((await grantOf(localId)).isActive.booleanValue, true);
});

test("an unknown address grants nothing", () => {
    const result = manage("grant", uniqueEmail());
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /no account has the address/);
});

// These stop before any request, so they never reach a live project.
for (const [name, parameters, message] of [
    ["a live project needs its ID repeated", ["grant", "--project", "dedications-staging", "--email", "a@example.com"], /--confirm dedications-staging/],
    ["a different confirmation is refused", ["grant", "--project", "dedications-production", "--email", "a@example.com", "--confirm", "dedications-staging"], /--confirm dedications-production/],
    ["the emulator flag only accepts the demo project", ["grant", "--project", "dedications-staging", "--emulator", "--email", "a@example.com"], /Refusing to use a project other than/],
    ["the demo project needs the emulator flag", ["list", "--project", demoProjectId, "--confirm", demoProjectId], /Add --emulator/],
]) {
    test(name, () => {
        const result = run(...parameters);
        assert.notEqual(result.status, 0);
        assert.match(result.stderr, message);
    });
}

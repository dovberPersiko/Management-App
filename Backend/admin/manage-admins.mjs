// Grants and revokes administrator access. Clients cannot do either: the Security Rules refuse
// every write to `admins`, so this runs with the credentials of a project owner.
//
//   node Backend/admin/manage-admins.mjs grant  --project <id> --email <email> --confirm <id>
//   node Backend/admin/manage-admins.mjs revoke --project <id> --email <email> --confirm <id> [--disable]
//   node Backend/admin/manage-admins.mjs list   --project <id> --confirm <id>
//
// The account must already exist in Firebase Authentication. Anyone can register an address
// through the public API unless sign-up is turned off, so `grant` refuses a new administrator
// whose account has already signed in. Check such an account before adding --allow-used-account.
// For a live project, sign in with
// `gcloud auth login` first. No key file is read or written.
// Add --emulator instead of --confirm to use the local emulators.
import { execFileSync } from "node:child_process";
import { parseArgs } from "node:util";
import { demoProjectId, requireDemoProject } from "../demo-project.mjs";

function fail(message) {
    console.error(`error: ${message}`);
    process.exit(1);
}

const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
        project: { type: "string" },
        email: { type: "string" },
        confirm: { type: "string" },
        emulator: { type: "boolean", default: false },
        disable: { type: "boolean", default: false },
        "allow-used-account": { type: "boolean", default: false },
    },
});

const [command, ...extra] = positionals;
if (!["grant", "revoke", "list"].includes(command) || extra.length > 0) {
    fail("the command is grant, revoke or list.");
}
const project = values.project ?? fail("--project is required.");
if (!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project)) fail(`${project} is not a Firebase project ID.`);
if (command !== "list" && !values.email) fail("--email is required.");
if (values.disable && command !== "revoke") fail("--disable only applies to revoke.");

if (values.emulator) {
    requireDemoProject(project);
} else {
    if (project.startsWith("demo-")) fail(`${demoProjectId} only exists in the emulators. Add --emulator.`);
    if (values.confirm !== project) fail(`this changes a live project. Repeat its ID: --confirm ${project}`);
}

function accessToken() {
    if (values.emulator) return "owner";
    return process.env.GOOGLE_OAUTH_ACCESS_TOKEN
        ?? execFileSync("gcloud", ["auth", "print-access-token"], { encoding: "utf8" }).trim();
}

const token = accessToken();
const accountsURL = values.emulator
    ? `http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/${project}`
    : `https://identitytoolkit.googleapis.com/v1/projects/${project}`;
const databaseName = `projects/${project}/databases/(default)`;
const firestoreURL = values.emulator
    ? "http://127.0.0.1:8080/v1"
    : "https://firestore.googleapis.com/v1";

async function request(url, body, { allowMissing = false } = {}) {
    const response = await fetch(url, {
        method: body ? "POST" : "GET",
        headers: {
            authorization: `Bearer ${token}`,
            "content-type": "application/json",
            ...(values.emulator ? {} : { "x-goog-user-project": project }),
        },
        body: body && JSON.stringify(body),
    });
    if (allowMissing && response.status === 404) return null;
    if (!response.ok) fail(`${url} returned ${response.status}: ${await response.text()}`);
    return response.json();
}

async function findAccount(query) {
    const result = await request(`${accountsURL}/accounts:lookup`, query);
    return result.users?.[0];
}

const grantName = (userId) => `${databaseName}/documents/admins/${userId}`;

function readGrant(userId) {
    const url = `${firestoreURL}/${databaseName}/documents/admins/${encodeURIComponent(userId)}`;
    return request(url, undefined, { allowMissing: true });
}

async function writeGrant(userId, isActive, isNew) {
    const serverTime = (fieldPath) => ({ fieldPath, setToServerValue: "REQUEST_TIME" });
    await request(`${firestoreURL}/${databaseName}/documents:commit`, {
        writes: [{
            update: {
                name: grantName(userId),
                fields: {
                    role: { stringValue: "administrator" },
                    isActive: { booleanValue: isActive },
                },
            },
            updateMask: { fieldPaths: ["role", "isActive"] },
            updateTransforms: [...(isNew ? [serverTime("createdAt")] : []), serverTime("updatedAt")],
        }],
    });
}

async function* allGrants() {
    let pageToken = "";
    do {
        const page = await request(
            `${firestoreURL}/${databaseName}/documents/admins?pageSize=100&pageToken=${encodeURIComponent(pageToken)}`);
        yield* page.documents ?? [];
        pageToken = page.nextPageToken ?? "";
    } while (pageToken);
}

const isoTime = (milliseconds) => new Date(Number(milliseconds)).toISOString();

// Whether anyone has ever been issued a token for this account. The emulator sets `lastLoginAt`
// to the creation time even for an account that nobody signed in to.
const hasSignedIn = (account) => Boolean(account.lastRefreshAt)
    || (account.lastLoginAt !== undefined && account.lastLoginAt !== account.createdAt);

if (command === "list") {
    for await (const document of allGrants()) {
        const userId = document.name.split("/").pop();
        const account = await findAccount({ localId: [userId] });
        const state = document.fields.isActive?.booleanValue ? "active" : "revoked";
        console.log(`${state}\t${account?.email ?? "(no account)"}\t${userId}`);
    }
} else {
    const account = await findAccount({ email: [values.email] });
    if (!account) fail(`no account has the address ${values.email}. Create it in the Firebase console first.`);
    const userId = account.localId;
    const grant = await readGrant(userId);

    if (command === "grant") {
        // An owner-created account has never signed in. One that has may belong to a stranger who
        // registered the address first.
        if (!grant && hasSignedIn(account) && !values["allow-used-account"]) {
            fail(`the account for ${values.email} has already signed in (created ${isoTime(account.createdAt)}). `
                + "Someone else may have registered this address. "
                + "If you created it yourself, repeat with --allow-used-account.");
        }
        await writeGrant(userId, true, !grant);
        console.log(`${values.email} is an administrator of ${project}.`);
        if (account.disabled) console.log("The account is disabled and still cannot sign in.");
    } else {
        if (!grant && !values.disable) fail(`${values.email} is not an administrator of ${project}.`);
        // The grant goes first: the rules read it on every request, so access ends at once.
        if (grant) await writeGrant(userId, false, false);
        if (values.disable) {
            await request(`${accountsURL}/accounts:update`, {
                localId: userId,
                disableUser: true,
                validSince: String(Math.floor(Date.now() / 1000)),
            });
        }
        console.log(`${values.email} no longer administers ${project}${values.disable ? ", and the account is disabled" : ""}.`);
    }
}

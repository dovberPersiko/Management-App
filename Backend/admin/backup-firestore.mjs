// Copies every Firestore document to a file, and writes such a file into an empty database.
//
//   node Backend/admin/backup-firestore.mjs backup  --project <id> --file <path> --confirm <id>
//   node Backend/admin/backup-firestore.mjs restore --project <id> --file <path> --confirm <id>
//
// It works on the free plan. Every document read counts against the daily quota. For a live
// project, sign in with `gcloud auth login` first; no key file is read or written. Add
// --emulator instead of --confirm to use the local emulators. `restore` refuses a database that
// holds anything but administrator grants, so it cannot overwrite data. It leaves the grants as
// they are: an old backup would give access back to people it was taken from.
//
// The file holds everything, including drafts and names: keep it out of Git and somewhere safe.
// Authentication accounts are not in it.
import { execFileSync } from "node:child_process";
import { readFile, writeFile } from "node:fs/promises";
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
        file: { type: "string" },
        confirm: { type: "string" },
        emulator: { type: "boolean", default: false },
    },
});

const [command, ...extra] = positionals;
if (!["backup", "restore"].includes(command) || extra.length > 0) fail("the command is backup or restore.");
const project = values.project ?? fail("--project is required.");
const file = values.file ?? fail("--file is required.");
if (!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project)) fail(`${project} is not a Firebase project ID.`);

if (values.emulator) {
    requireDemoProject(project);
} else {
    if (project.startsWith("demo-")) fail(`${demoProjectId} only exists in the emulators. Add --emulator.`);
    if (values.confirm !== project) fail(`this reads or writes a live project. Repeat its ID: --confirm ${project}`);
}

const token = values.emulator
    ? "owner"
    : process.env.GOOGLE_OAUTH_ACCESS_TOKEN
        ?? execFileSync("gcloud", ["auth", "print-access-token"], { encoding: "utf8" }).trim();
const origin = values.emulator ? "http://127.0.0.1:8080/v1" : "https://firestore.googleapis.com/v1";
const root = `projects/${project}/databases/(default)/documents`;

async function request(path, body) {
    const response = await fetch(`${origin}/${path}`, {
        method: body ? "POST" : "GET",
        headers: {
            authorization: `Bearer ${token}`,
            "content-type": "application/json",
            ...(values.emulator ? {} : { "x-goog-user-project": project }),
        },
        body: body && JSON.stringify(body),
    });
    if (!response.ok) fail(`${path} returned ${response.status}: ${await response.text()}`);
    return response.json();
}

// The path of a document, with each part escaped for a URL.
const escaped = (name) => name.split("/").map(encodeURIComponent).join("/");

async function collectionIds(parent) {
    const ids = [];
    let pageToken;
    do {
        const page = await request(`${escaped(parent)}:listCollectionIds`, { pageSize: 100, pageToken });
        ids.push(...(page.collectionIds ?? []));
        pageToken = page.nextPageToken;
    } while (pageToken);
    return ids;
}

// Every document under `parent`, however deep. `showMissing` also finds a document that does not
// exist but still has collections under it.
async function* documentsUnder(parent) {
    for (const collection of await collectionIds(parent)) {
        let pageToken = "";
        do {
            const page = await request(`${escaped(`${parent}/${collection}`)}`
                + `?pageSize=300&showMissing=true&pageToken=${encodeURIComponent(pageToken)}`);
            for (const document of page.documents ?? []) {
                if (document.createTime) {
                    yield { path: document.name.slice(root.length + 1), fields: document.fields ?? {} };
                }
                yield* documentsUnder(document.name);
            }
            pageToken = page.nextPageToken ?? "";
        } while (pageToken);
    }
}

if (command === "backup") {
    const documents = [];
    for await (const document of documentsUnder(root)) documents.push(document);
    documents.sort((first, second) => first.path.localeCompare(second.path));
    const backup = { project, takenAt: new Date().toISOString(), documents };
    // `wx` keeps an earlier backup from being overwritten.
    await writeFile(file, `${JSON.stringify(backup, null, 1)}\n`, { flag: "wx", mode: 0o600 });
    console.log(`Saved ${documents.length} documents of ${project} to ${file}.`);
} else {
    const backup = JSON.parse(await readFile(file, "utf8"));
    if (!Array.isArray(backup.documents)) fail(`${file} is not a backup.`);
    const documents = backup.documents.filter(({ path }) => !path.startsWith("admins/"));
    const present = (await collectionIds(root)).filter((collection) => collection !== "admins");
    if (present.length > 0) fail(`${project} is not empty (${present.join(", ")}). Restore only into an empty database.`);
    // Values are written as they were read, so their types, timestamps included, are kept.
    // A hundred of the largest possible records stay below Firestore's 10 MiB request limit.
    for (let start = 0; start < documents.length; start += 100) {
        await request(`${escaped(root)}:commit`, {
            writes: documents.slice(start, start + 100).map(({ path, fields }) => ({
                update: { name: `${root}/${path}`, fields },
            })),
        });
    }
    console.log(`Restored ${documents.length} documents of ${backup.project} into ${project}, without the administrator grants.`);
}

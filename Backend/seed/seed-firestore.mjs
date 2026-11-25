import { readFile } from "node:fs/promises";

const seedURL = new URL("./firestore-seed.json", import.meta.url);
const seed = JSON.parse(await readFile(seedURL, "utf8"));
const projectId = process.env.FIREBASE_PROJECT_ID ?? seed.projectId;
const emulatorHost = process.env.FIRESTORE_EMULATOR_HOST ?? "127.0.0.1:8080";
const emulatorURL = new URL(`http://${emulatorHost}`);

if (!projectId.startsWith("demo-")) {
    throw new Error(`Refusing to seed non-demo Firebase project: ${projectId}`);
}

if (!["127.0.0.1", "localhost", "::1"].includes(emulatorURL.hostname)) {
    throw new Error(`Refusing to seed non-local Firestore host: ${emulatorURL.hostname}`);
}

const databaseRoot = `${emulatorURL.origin}/v1/projects/${encodeURIComponent(projectId)}`
    + "/databases/(default)/documents";
const clearURL = `${emulatorURL.origin}/emulator/v1/projects/${encodeURIComponent(projectId)}`
    + "/databases/(default)/documents";
const headers = {
    Authorization: "Bearer owner",
    "Content-Type": "application/json",
};

if (process.env.SEED_DRY_RUN === "1") {
    for (const document of seed.documents) {
        firestoreMap(document.data);
    }
    console.log(`Validated ${seed.documents.length} seed documents for ${projectId}.`);
} else {
    await request(clearURL, { method: "DELETE", headers });

    for (const document of seed.documents) {
        const encodedPath = document.path.split("/").map(encodeURIComponent).join("/");
        await request(`${databaseRoot}/${encodedPath}`, {
            method: "PATCH",
            headers,
            body: JSON.stringify({ fields: firestoreMap(document.data) }),
        });
    }

    console.log(`Seeded ${seed.documents.length} documents into ${projectId}.`);
}

async function request(url, options) {
    const response = await fetch(url, options);
    if (!response.ok) {
        const body = await response.text();
        throw new Error(`${options.method} ${url} failed (${response.status}): ${body}`);
    }
}

function firestoreMap(value) {
    return Object.fromEntries(
        Object.entries(value).map(([key, item]) => [key, firestoreValue(item)])
    );
}

function firestoreValue(value) {
    if (value === null) {
        return { nullValue: null };
    }
    if (typeof value === "string") {
        return { stringValue: value };
    }
    if (typeof value === "boolean") {
        return { booleanValue: value };
    }
    if (typeof value === "number") {
        return Number.isInteger(value)
            ? { integerValue: String(value) }
            : { doubleValue: value };
    }
    if (Array.isArray(value)) {
        return { arrayValue: { values: value.map(firestoreValue) } };
    }
    if (typeof value === "object" && Object.keys(value).length === 1 && value.$timestamp) {
        return { timestampValue: value.$timestamp };
    }
    if (typeof value === "object") {
        return { mapValue: { fields: firestoreMap(value) } };
    }
    throw new Error(`Unsupported seed value: ${String(value)}`);
}

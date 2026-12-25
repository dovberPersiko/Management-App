import { after, before, beforeEach, test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { deleteApp, initializeApp } from "firebase/app";
import {
  connectAuthEmulator,
  createUserWithEmailAndPassword,
  getAuth,
  signOut,
} from "firebase/auth";
import {
  connectFirestoreEmulator,
  doc,
  getDocFromServer,
  getFirestore,
  serverTimestamp,
} from "firebase/firestore";
import { requireDemoProject } from "../demo-project.mjs";

const projectId = requireDemoProject(process.env.GCLOUD_PROJECT ?? "demo-dedications-local");
const fixedDate = new Date("2026-01-01T00:00:00Z");
let testEnvironment;

before(async () => {
  const rules = await readFile(new URL("../firestore.rules", import.meta.url), "utf8");
  testEnvironment = await initializeTestEnvironment({
    projectId,
    firestore: { rules },
  });
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await seedFirestore();
});

after(async () => {
  await testEnvironment.cleanup();
});

test("unauthenticated consumers read only published content", async () => {
  const database = testEnvironment.unauthenticatedContext().firestore();

  await assertSucceeds(database.doc("publishedApps/sample-app").get());
  await assertSucceeds(database.collection("publishedApps").get());
  await assertSucceeds(
    database.doc("publishedApps/sample-app/dedications/public-dedication").get(),
  );
  await assertSucceeds(
    database.collection("publishedApps/sample-app/dedications").get(),
  );
  await assertFails(database.doc("apps/sample-app").get());
  await assertFails(database.doc("dedicationTypes/memorial").get());
  await assertFails(database.doc("admins/admin-user").get());
  await assertFails(database.doc("unknown/record").get());
  await assertFails(
    database.doc("publishedApps/hidden-app/dedications/orphaned-dedication").get(),
  );
});

test("unauthenticated callers cannot write any managed collection", async () => {
  const database = testEnvironment.unauthenticatedContext().firestore();

  await assertFails(database.doc("apps/blocked-app").set(applicationData()));
  await assertFails(
    database.doc("publishedApps/sample-app").update({ publishedAt: serverTimestamp() }),
  );
  await assertFails(database.doc("publishedApps/sample-app").delete());
  await assertFails(database.doc("admins/attacker").set(administratorData()));
});

test("authenticated non-administrators cannot access administration data", async () => {
  const database = testEnvironment.authenticatedContext("ordinary-user").firestore();

  await assertFails(database.doc("admins/ordinary-user").get());
  await assertFails(database.doc("apps/sample-app").get());
  await assertFails(database.collection("apps").get());
  await assertFails(
    database.doc("apps/sample-app/dedications/public-dedication").get(),
  );
  await assertFails(
    database.doc("dedicationTypes/memorial").update({ updatedAt: serverTimestamp() }),
  );
  await assertFails(
    database.doc("publishedApps/sample-app/dedications/public-dedication").delete(),
  );
});

test("authorized administrators can perform valid administrative operations", async () => {
  const database = adminDatabase();

  await assertSucceeds(database.doc("admins/admin-user").get());
  await assertSucceeds(database.doc("apps/sample-app").get());
  await assertSucceeds(database.collection("apps").get());
  await assertSucceeds(
    database.doc("apps/sample-app/dedications/public-dedication").get(),
  );

  await assertSucceeds(
    database.doc("apps/inactive-app").set(applicationData({ isActive: false })),
  );
  await assertSucceeds(
    database
      .doc("apps/sample-app/dedications/inactive-dedication")
      .set(dedicationData({ isActive: false })),
  );
  await assertSucceeds(
    database.doc("dedicationTypes/community").set(dedicationTypeData()),
  );
  await assertSucceeds(
    database.doc("dedicationTypes/community").update({
      sortOrder: 1,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(database.doc("apps/inactive-app").delete());
  await assertSucceeds(database.doc("dedicationTypes/community").delete());
});

test("canonical BCP 47 language identifiers are accepted", async () => {
  const database = adminDatabase();

  await assertSucceeds(
    database.doc("apps/canonical-languages").set(
      applicationData({
        supportedLanguages: ["en-US", "zh-Hant-TW", "x-internal", "en-GB-oed"],
        defaultLanguage: "en-US",
        isActive: false,
      }),
    ),
  );
});

test("clients cannot grant, enumerate, modify, or revoke administrator access", async () => {
  const admin = adminDatabase();
  const ordinary = testEnvironment.authenticatedContext("ordinary-user").firestore();

  await assertFails(admin.collection("admins").get());
  await assertFails(
    admin.doc("admins/admin-user").update({ updatedAt: serverTimestamp() }),
  );
  await assertFails(admin.doc("admins/admin-user").delete());
  await assertFails(admin.doc("admins/new-admin").set(administratorData()));
  await assertFails(ordinary.doc("admins/ordinary-user").set(administratorData()));
});

test("invalid application and dedication structures are rejected", async () => {
  const database = adminDatabase();
  const missingDefaultLanguage = applicationData({ isActive: false });
  delete missingDefaultLanguage.defaultLanguage;

  await assertFails(database.doc("apps/missing-field").set(missingDefaultLanguage));
  await assertFails(
    database.doc("apps/blank-name").set(
      applicationData({
        name: " \t\n\u00a0",
        isActive: false,
      }),
    ),
  );
  await assertFails(
    database.doc("apps/wrong-type").set(applicationData({ isActive: "yes" })),
  );
  await assertFails(
    database.doc("apps/unknown-field").set(
      applicationData({ isActive: false, privileged: true }),
    ),
  );
  await assertFails(
    database.doc("apps/client-timestamp").set(
      applicationData({
        isActive: false,
        createdAt: fixedDate,
        updatedAt: fixedDate,
      }),
    ),
  );
  await assertFails(
    database.doc("apps/noncanonical-languages").set(
      applicationData({
        supportedLanguages: ["en-US", "en-us"],
        defaultLanguage: "en-US",
        isActive: false,
      }),
    ),
  );
  await assertFails(
    database.doc("apps/too-many-languages").set(
      applicationData({
        supportedLanguages: ["en", "he", "fr", "de", "es", "it"],
        defaultLanguage: "en",
        isActive: false,
      }),
    ),
  );
  await assertFails(
    database.doc("apps/_reserved").set(applicationData({ isActive: false })),
  );
  await assertFails(
    database
      .doc("apps/sample-app/dedications/unsupported-placement")
      .set(dedicationData({ isActive: false, placements: ["home"] })),
  );
  await assertFails(
    database.doc("apps/sample-app/dedications/duplicate-placement").set(
      dedicationData({
        isActive: false,
        placements: ["splash", "splash"],
      }),
    ),
  );
  await assertFails(
    database.doc("apps/sample-app/dedications/invalid-schedule").set(
      dedicationData({
        isActive: false,
        startDate: new Date("2026-02-02T00:00:00Z"),
        endDate: new Date("2026-02-01T00:00:00Z"),
      }),
    ),
  );
  await assertFails(
    database.doc("apps/sample-app/dedications/missing-translation").set(
      dedicationData({
        isActive: false,
        translations: { en: translationData() },
      }),
    ),
  );
  await assertFails(
    database
      .doc("apps/sample-app/dedications/missing-type")
      .set(dedicationData({ isActive: false, typeId: "missing-type" })),
  );
  await assertFails(
    database.doc("apps/sample-app/dedications/invalid-translation").set(
      dedicationData({
        isActive: false,
        translations: {
          en: translationData({ imageURL: "https://example.com/image.png" }),
          he: translationData({ title: "לזכות", name: "ישראל" }),
        },
      }),
    ),
  );
  await assertFails(
    database.doc("apps/sample-app/dedications/blank-translation").set(
      dedicationData({
        isActive: false,
        translations: {
          en: translationData({ description: "\t\n" }),
          he: translationData({ title: "לזכות", name: "ישראל" }),
        },
      }),
    ),
  );
  await assertFails(
    database.doc("dedicationTypes/invalid-type").set(
      dedicationTypeData({ localizedTitles: { en: 7, he: "כותרת" } }),
    ),
  );
});

test("dedications cannot be attached to a missing or different application", async () => {
  const database = adminDatabase();

  await assertFails(
    database
      .doc("apps/missing-app/dedications/orphan")
      .set(dedicationData({ isActive: false })),
  );
  await assertFails(
    database
      .doc("publishedApps/different-app/dedications/public-dedication")
      .set(publishedDedicationData()),
  );
});

test("active administrative and published application records are atomic", async () => {
  const database = adminDatabase();
  const privatePath = "apps/atomic-app";
  const publicPath = "publishedApps/atomic-app";

  await assertFails(database.doc(privatePath).set(applicationData()));
  await assertFails(database.doc(publicPath).set(publishedApplicationData()));

  const batch = database.batch();
  batch.set(database.doc(privatePath), applicationData());
  batch.set(database.doc(publicPath), publishedApplicationData());
  await assertSucceeds(batch.commit());

  const consumer = testEnvironment.unauthenticatedContext().firestore();
  await assertSucceeds(consumer.doc(publicPath).get());
});

test("active private and public dedication records must be written atomically", async () => {
  const database = adminDatabase();
  const privatePath = "apps/sample-app/dedications/atomic-dedication";
  const publicPath = "publishedApps/sample-app/dedications/atomic-dedication";

  await assertFails(database.doc(privatePath).set(dedicationData()));
  await assertFails(database.doc(publicPath).set(publishedDedicationData()));

  const validBatch = database.batch();
  validBatch.set(database.doc(privatePath), dedicationData());
  validBatch.set(database.doc(publicPath), publishedDedicationData());
  validBatch.update(database.doc("publishedApps/sample-app"), {
    publishedAt: serverTimestamp(),
  });
  await assertSucceeds(validBatch.commit());

  await assertFails(
    database.doc(privatePath).update({
      isFeatured: false,
      updatedAt: serverTimestamp(),
    }),
  );
  await assertFails(
    database.doc(publicPath).update({ publishedAt: serverTimestamp() }),
  );

  const updateBatch = database.batch();
  updateBatch.update(database.doc(privatePath), {
    isFeatured: false,
    updatedAt: serverTimestamp(),
  });
  updateBatch.update(database.doc(publicPath), {
    isFeatured: false,
    publishedAt: serverTimestamp(),
  });
  updateBatch.update(database.doc("publishedApps/sample-app"), {
    publishedAt: serverTimestamp(),
  });
  await assertSucceeds(updateBatch.commit());
});

test("inactive applications stage active dedications behind the public gate", async () => {
  const database = adminDatabase();
  await assertSucceeds(
    database.doc("apps/staged-app").set(applicationData({ isActive: false })),
  );

  const stagedBatch = database.batch();
  stagedBatch.set(
    database.doc("apps/staged-app/dedications/staged-dedication"),
    dedicationData(),
  );
  stagedBatch.set(
    database.doc("publishedApps/staged-app/dedications/staged-dedication"),
    publishedDedicationData(),
  );
  await assertSucceeds(stagedBatch.commit());

  const consumer = testEnvironment.unauthenticatedContext().firestore();
  await assertFails(
    consumer.doc("publishedApps/staged-app/dedications/staged-dedication").get(),
  );

  const activationBatch = database.batch();
  activationBatch.update(database.doc("apps/staged-app"), {
    isActive: true,
    updatedAt: serverTimestamp(),
  });
  activationBatch.set(
    database.doc("publishedApps/staged-app"),
    publishedApplicationData(),
  );
  await assertSucceeds(activationBatch.commit());
  await assertSucceeds(
    consumer.doc("publishedApps/staged-app/dedications/staged-dedication").get(),
  );
});

test("mismatched administrative and published projections are rejected", async () => {
  const database = adminDatabase();
  const privatePath = "apps/sample-app/dedications/mismatched-dedication";
  const publicPath = "publishedApps/sample-app/dedications/mismatched-dedication";
  const batch = database.batch();

  batch.set(database.doc(privatePath), dedicationData());
  batch.set(
    database.doc(publicPath),
    publishedDedicationData({ sortOrder: 999 }),
  );
  batch.update(database.doc("publishedApps/sample-app"), {
    publishedAt: serverTimestamp(),
  });

  await assertFails(batch.commit());
  await assertFails(
    database.doc("publishedApps/sample-app").set(
      publishedApplicationData({ schemaVersion: 2 }),
    ),
  );
});

test("active dedication deletion removes the private and public records atomically", async () => {
  const database = adminDatabase();
  const privateDocument = database.doc(
    "apps/sample-app/dedications/public-dedication",
  );
  const publicDocument = database.doc(
    "publishedApps/sample-app/dedications/public-dedication",
  );

  await assertFails(privateDocument.delete());

  const batch = database.batch();
  batch.delete(privateDocument);
  batch.delete(publicDocument);
  batch.update(database.doc("publishedApps/sample-app"), {
    publishedAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());

  const privateSnapshot = await assertSucceeds(privateDocument.get());
  const publicSnapshot = await assertSucceeds(publicDocument.get());
  assert.equal(privateSnapshot.exists, false);
  assert.equal(publicSnapshot.exists, false);
});

test("application deactivation atomically removes the public visibility gate", async () => {
  const database = adminDatabase();
  const privateApp = database.doc("apps/sample-app");
  const publicApp = database.doc("publishedApps/sample-app");

  await assertFails(
    privateApp.update({ isActive: false, updatedAt: serverTimestamp() }),
  );

  const batch = database.batch();
  batch.update(privateApp, { isActive: false, updatedAt: serverTimestamp() });
  batch.delete(publicApp);
  await assertSucceeds(batch.commit());

  const consumer = testEnvironment.unauthenticatedContext().firestore();
  await assertFails(
    consumer.doc("publishedApps/sample-app/dedications/public-dedication").get(),
  );
});

test("administrator revocation applies immediately", async () => {
  const database = adminDatabase();

  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc("admins/admin-user").update({
      isActive: false,
      updatedAt: fixedDate,
    });
  });

  await assertFails(database.doc("apps/sample-app").get());
});

test("an open listener on the grant ends when the grant is removed", async () => {
  // The admin app relies on this to return to the sign-in screen.
  const database = adminDatabase();
  const events = [];
  let notify;
  const next = () => new Promise((resolve) => {
    if (events.length > 0) resolve(events.shift());
    else notify = () => resolve(events.shift());
  });
  const push = (event) => {
    events.push(event);
    notify?.();
    notify = undefined;
  };
  const stop = database.doc("admins/admin-user").onSnapshot(
    (snapshot) => push(snapshot.data().isActive ? "active" : "inactive"),
    (error) => push(error.code),
  );
  assert.equal(await next(), "active");

  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc("admins/admin-user").update({ isActive: false });
  });

  assert.equal(await next(), "permission-denied");
  stop();
});

test("email-password emulator identity works only while signed in", async () => {
  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const app = initializeApp(
    { apiKey: "demo-api-key", projectId },
    `auth-rules-${suffix}`,
  );
  const auth = getAuth(app);
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
  const credential = await createUserWithEmailAndPassword(
    auth,
    `admin-${suffix}@example.com`,
    "local-test-password",
  );

  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc(`admins/${credential.user.uid}`).set(
      administratorData({ createdAt: fixedDate, updatedAt: fixedDate }),
    );
  });

  const database = getFirestore(app);
  connectFirestoreEmulator(database, "127.0.0.1", 8080);
  await assert.doesNotReject(getDocFromServer(doc(database, "apps/sample-app")));

  await signOut(auth);
  await assert.rejects(getDocFromServer(doc(database, "apps/sample-app")));
  await deleteApp(app);
});

function adminDatabase() {
  return testEnvironment.authenticatedContext("admin-user").firestore();
}

function administratorData(overrides = {}) {
  return {
    role: "administrator",
    isActive: true,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function applicationData(overrides = {}) {
  return {
    name: "Sample App",
    bundleIdentifier: "com.example.sample-app",
    supportedLanguages: ["en", "he"],
    defaultLanguage: "en",
    isActive: true,
    activeDedicationCount: 0,
    featuredDedicationCount: 0,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function translationData(overrides = {}) {
  return {
    title: "For success",
    name: "Example Person",
    ...overrides,
  };
}

function dedicationData(overrides = {}) {
  return {
    typeId: "memorial",
    translations: {
      en: translationData(),
      he: translationData({ title: "לזכות", name: "ישראל" }),
    },
    isFeatured: true,
    placements: ["dedicationsScreen", "splash"],
    isActive: true,
    sortOrder: 0,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function dedicationTypeData(overrides = {}) {
  return {
    localizedTitles: { en: "Memorial", he: "לעילוי נשמת" },
    sortOrder: 0,
    isActive: true,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function publishedApplicationData(overrides = {}) {
  return {
    schemaVersion: 1,
    supportedLanguages: ["en", "he"],
    defaultLanguage: "en",
    publishedAt: serverTimestamp(),
    ...overrides,
  };
}

function publishedDedicationData(overrides = {}) {
  return {
    schemaVersion: 1,
    typeId: "memorial",
    typeTitles: { en: "Memorial", he: "לעילוי נשמת" },
    translations: {
      en: translationData(),
      he: translationData({ title: "לזכות", name: "ישראל" }),
    },
    isFeatured: true,
    placements: ["dedicationsScreen", "splash"],
    sortOrder: 0,
    publishedAt: serverTimestamp(),
    ...overrides,
  };
}

async function seedFirestore() {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const database = context.firestore();
    await database.doc("admins/admin-user").set(
      administratorData({ createdAt: fixedDate, updatedAt: fixedDate }),
    );
    await database.doc("admins/ordinary-user").set({
      role: "viewer",
      isActive: true,
      createdAt: fixedDate,
      updatedAt: fixedDate,
    });
    await database.doc("apps/sample-app").set(
      applicationData({ createdAt: fixedDate, updatedAt: fixedDate }),
    );
    await database.doc("dedicationTypes/memorial").set(
      dedicationTypeData({ createdAt: fixedDate, updatedAt: fixedDate }),
    );
    await database.doc("apps/sample-app/dedications/public-dedication").set(
      dedicationData({ createdAt: fixedDate, updatedAt: fixedDate }),
    );
    await database.doc("publishedApps/sample-app").set(
      publishedApplicationData({ publishedAt: fixedDate }),
    );
    await database
      .doc("publishedApps/sample-app/dedications/public-dedication")
      .set(publishedDedicationData({ publishedAt: fixedDate }));
    await database
      .doc("publishedApps/hidden-app/dedications/orphaned-dedication")
      .set(publishedDedicationData({ publishedAt: fixedDate }));
  });
}

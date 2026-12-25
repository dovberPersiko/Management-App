// Authorization and integrity tests for the security rules.
import { after, before, beforeEach, describe, test } from "node:test";
import assert from "node:assert/strict";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import { deleteApp, initializeApp } from "firebase/app";
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth, signOut } from "firebase/auth";
import { connectFirestoreEmulator, doc, getDocFromServer, getFirestore, serverTimestamp } from "firebase/firestore";
import { createApplication, deleteType, saveType } from "./client.mjs";
import { environment } from "./environment.mjs";
import {
  administratorId,
  appId,
  bundleIdentifier,
  content,
  fixedDate,
  presentation,
  publicRecord,
  record,
  scenarios,
  seed,
  transaction,
} from "./scenarios.mjs";

let testEnvironment;
const published = "published-one";
const draft = "draft-one";
const archived = "archived-one";
const deleted = "deleted-one";

const records = {
  [published]: record(),
  [draft]: record({ status: "draft", published: null }),
  [archived]: record({ status: "archived" }),
  [deleted]: record({ status: "unpublished", deletedAt: fixedDate }),
};

before(async () => {
  testEnvironment = await environment();
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await seedRecords(records);
});

after(async () => {
  await testEnvironment.cleanup();
});

async function seedRecords(values) {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await seed(context.firestore(), values);
  });
}

async function arrange(change) {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await change(context.firestore());
  });
}

const administrator = () => testEnvironment.authenticatedContext(administratorId).firestore();

const outsiders = {
  "an anonymous reader": () => testEnvironment.unauthenticatedContext().firestore(),
  "a signed-in user without a grant": () => testEnvironment.authenticatedContext("ordinary-user").firestore(),
  "a revoked administrator": () => testEnvironment.authenticatedContext("revoked-user").firestore(),
};

const privateDocuments = [
  `admins/${administratorId}`,
  `apps/${appId}`,
  `apps/${appId}/dedications/${published}`,
  `bundleIdentifiers/${bundleIdentifier}`,
  "dedicationTypes/memorial",
  "unknown/record",
];
const privateCollections = ["admins", "apps", `apps/${appId}/dedications`, "bundleIdentifiers", "dedicationTypes"];
const publicDocuments = [
  `publishedApps/${appId}`,
  `publishedApps/${appId}/dedications/${published}`,
  "publishedDedicationTypes/memorial",
  "publishedCatalog/current",
];
const publicCollections = [`publishedApps/${appId}/dedications`, "publishedDedicationTypes"];

for (const [name, database] of Object.entries(outsiders)) {
  describe(name, () => {
    beforeEach(async () => {
      await arrange(async (firestore) => {
        await firestore.doc("admins/revoked-user").set({ role: "administrator", isActive: false });
      });
    });

    test("reads the public documents", async () => {
      for (const path of publicDocuments) await assertSucceeds(database().doc(path).get());
      for (const path of publicCollections) await assertSucceeds(database().collection(path).get());
    });

    test("reads nothing private and cannot list the applications", async () => {
      for (const path of privateDocuments) await assertFails(database().doc(path).get());
      for (const path of [...privateCollections, "publishedApps"]) {
        await assertFails(database().collection(path).get());
      }
    });

    test("writes nothing", async () => {
      for (const path of [...privateDocuments, ...publicDocuments]) {
        await assertFails(database().doc(path).set({ role: "administrator", isActive: true }));
        await assertFails(database().doc(path).delete());
      }
      await assertFails(createApplication(database()));
      await assertFails(saveType(database(), "recovery", { localizedTitles: { en: "Recovery" }, sortOrder: 3 }, { create: true }));
      await assertFails(scenarios["move a published record"].build(database()).commit());
    });
  });
}

describe("an administrator", () => {
  test("reads the private and public documents", async () => {
    for (const path of [...privateDocuments.slice(0, -1), ...publicDocuments]) {
      await assertSucceeds(administrator().doc(path).get());
    }
    for (const path of privateCollections.slice(1)) await assertSucceeds(administrator().collection(path).get());
  });

  test("cannot write grants, list them or read another one", async () => {
    await assertFails(administrator().doc(`admins/${administratorId}`).update({ isActive: true, role: "administrator" }));
    await assertFails(administrator().doc("admins/new-admin").set({ role: "administrator", isActive: true }));
    await assertFails(administrator().doc("admins/new-admin").get());
    await assertFails(administrator().collection("admins").get());
  });
});

describe("an administrator's access", () => {
  const grant = () => `admins/${administratorId}`;
  const revoke = () => arrange((firestore) => firestore.doc(grant()).update({ isActive: false }));

  test("ends as soon as the grant is removed", async () => {
    const database = administrator();
    await assertSucceeds(database.doc(`apps/${appId}`).get());
    await revoke();
    await assertFails(database.doc(`apps/${appId}`).get());
  });

  test("ends an open listener on the grant when the grant is removed", async () => {
    // The admin app relies on this to return to the sign-in screen.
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
    const stop = administrator().doc(grant()).onSnapshot(
      (snapshot) => push(snapshot.data().isActive ? "active" : "inactive"),
      (error) => push(error.code),
    );
    assert.equal(await next(), "active");
    await revoke();
    assert.equal(await next(), "permission-denied");
    stop();
  });

  test("works with an Authentication identity only while it is signed in", async () => {
    const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    const app = initializeApp(
      { apiKey: "demo-api-key", projectId: testEnvironment.projectId },
      `auth-rules-${suffix}`,
    );
    const auth = getAuth(app);
    connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
    const credential = await createUserWithEmailAndPassword(auth, `admin-${suffix}@example.com`, "local-test-password");
    await arrange((firestore) => firestore.doc(`admins/${credential.user.uid}`).set({ role: "administrator", isActive: true }));

    const database = getFirestore(app);
    connectFirestoreEmulator(database, "127.0.0.1", 8080);
    await assert.doesNotReject(getDocFromServer(doc(database, `apps/${appId}`)));

    await signOut(auth);
    await assert.rejects(getDocFromServer(doc(database, `apps/${appId}`)));
    await deleteApp(app);
  });
});

// The integrity gaps that PLAN.md section 2 found in V1.
describe("gaps of V1", () => {
  test("a counter cannot be set without a dedication change", async () => {
    await assertFails(administrator().doc(`apps/${appId}`).update({ dedicationCount: 9999 }));
    await assertFails(administrator().doc(`apps/${appId}`).update({ dedicationCount: 9999, lastDedication: published }));
    await assertFails(administrator().doc("dedicationTypes/memorial").update({ referenceCount: 0 }));
  });

  test("a dedication cannot be created without its counters", async () => {
    const change = transaction(administrator(), "new-one");
    change.write(record({ status: "draft", published: null, revision: 0, createdAt: serverTimestamp() }));
    await assertFails(change.batch.commit());
  });

  test("an application with dedications cannot be deleted", async () => {
    const database = administrator();
    const batch = database.batch();
    batch.delete(database.doc(`apps/${appId}`));
    batch.delete(database.doc(`publishedApps/${appId}`));
    batch.delete(database.doc(`bundleIdentifiers/${bundleIdentifier}`));
    await assertFails(batch.commit());
  });

  test("a dedication type in use cannot be deleted", async () => {
    await assertFails(deleteType(administrator(), "memorial"));
  });

  test("the default language is fixed while dedications exist", async () => {
    const database = administrator();
    const batch = database.batch();
    batch.update(database.doc(`apps/${appId}`), { defaultLanguage: "he", updatedAt: serverTimestamp() });
    batch.update(database.doc(`publishedApps/${appId}`), { defaultLanguage: "he", revision: serverTimestamp() });
    await assertFails(batch.commit());

    await testEnvironment.clearFirestore();
    await seedRecords({});
    const allowed = database.batch();
    allowed.update(database.doc(`apps/${appId}`), { defaultLanguage: "he", updatedAt: serverTimestamp() });
    allowed.update(database.doc(`publishedApps/${appId}`), { defaultLanguage: "he", revision: serverTimestamp() });
    await assertSucceeds(allowed.commit());
  });

  test("two applications cannot share a bundle identifier, in any letter case", async () => {
    await assertFails(createApplication(administrator(), { bundleIdentifier }));
    await assertFails(createApplication(administrator(), { bundleIdentifier: "com.Example.App-One" }));
    await assertFails(createApplication(administrator(), { bundleIdentifier, reserve: false }));
  });

  test("published applications cannot be listed", async () => {
    await assertFails(testEnvironment.unauthenticatedContext().firestore().collection("publishedApps").get());
  });
});

describe("applications", () => {
  test("are created with a reservation and a public document", async () => {
    await assertSucceeds(createApplication(administrator()));
  });

  test("accept canonical BCP 47 language identifiers", async () => {
    await assertSucceeds(createApplication(administrator(), {
      isActive: false,
      overrides: { supportedLanguages: ["en-US", "zh-Hant-TW", "x-internal", "en-GB-oed"], defaultLanguage: "en-US" },
    }));
  });

  test("are created without a public document while inactive", async () => {
    await assertFails(createApplication(administrator(), { isActive: false, publish: true }));
    await assertSucceeds(createApplication(administrator(), { isActive: false }));
  });

  test("need a reservation, a public document and valid settings", async () => {
    await assertFails(createApplication(administrator(), { reserve: false }));
    await assertFails(createApplication(administrator(), { publish: false }));
    await assertFails(createApplication(administrator(), { overrides: { dedicationCount: 1 } }));
    await assertFails(createApplication(administrator(), { overrides: { presentation: { ...presentation, featuredLimit: 21 } } }));
    await assertFails(createApplication(administrator(), { overrides: { supportedLanguages: ["en", "EN_us"] } }));
    await assertFails(createApplication(administrator(), { overrides: { secret: true } }));
  });

  test("publish changed display settings in the same commit", async () => {
    const database = administrator();
    const changed = { ...presentation, showsDescription: !presentation.showsDescription };
    const change = (publicSettings) => {
      const batch = database.batch();
      batch.update(database.doc(`apps/${appId}`), { presentation: changed, updatedAt: serverTimestamp() });
      if (publicSettings) {
        batch.update(database.doc(`publishedApps/${appId}`), { presentation: publicSettings, revision: serverTimestamp() });
      }
      return batch.commit();
    };
    await assertFails(change(null));
    await assertFails(change(presentation));
    await assertSucceeds(change(changed));
  });

  test("move their reservation when the bundle identifier changes", async () => {
    const database = administrator();
    const change = (releaseOld) => {
      const batch = database.batch();
      batch.update(database.doc(`apps/${appId}`), { bundleIdentifier: "com.example.renamed", updatedAt: serverTimestamp() });
      batch.set(database.doc("bundleIdentifiers/com.example.renamed"), { appId });
      if (releaseOld) batch.delete(database.doc(`bundleIdentifiers/${bundleIdentifier}`));
      batch.update(database.doc(`publishedApps/${appId}`), { revision: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(change(false));
    await assertSucceeds(change(true));
  });

  test("cannot lose their reservation or take another one", async () => {
    await assertFails(administrator().doc(`bundleIdentifiers/${bundleIdentifier}`).delete());
    await assertFails(administrator().doc(`bundleIdentifiers/${bundleIdentifier}`).set({ appId: "app-two" }));
  });

  test("hide their dedications while inactive and show them again", async () => {
    const database = administrator();
    const setActive = (isActive) => {
      const batch = database.batch();
      batch.update(database.doc(`apps/${appId}`), { isActive, updatedAt: serverTimestamp() });
      const publicPath = database.doc(`publishedApps/${appId}`);
      if (isActive) {
        batch.set(publicPath, { schemaVersion: 2, supportedLanguages: ["en", "he", "fr", "es", "ru"], defaultLanguage: "en", presentation, revision: serverTimestamp() });
      } else {
        batch.delete(publicPath);
      }
      return batch.commit();
    };
    const consumer = testEnvironment.unauthenticatedContext().firestore();

    await assertFails(database.doc(`apps/${appId}`).update({ isActive: false, updatedAt: serverTimestamp() }));
    await assertFails(database.doc(`publishedApps/${appId}`).delete());
    await assertSucceeds(setActive(false));
    await assertFails(consumer.doc(`publishedApps/${appId}/dedications/${published}`).get());
    await assertSucceeds(setActive(true));
    await assertSucceeds(consumer.doc(`publishedApps/${appId}/dedications/${published}`).get());
  });

  test("are deleted with their reservation and public document once empty", async () => {
    await testEnvironment.clearFirestore();
    await seedRecords({});
    const database = administrator();
    const batch = database.batch();
    batch.delete(database.doc(`apps/${appId}`));
    batch.delete(database.doc(`publishedApps/${appId}`));
    batch.delete(database.doc(`bundleIdentifiers/${bundleIdentifier}`));
    await assertSucceeds(batch.commit());
  });
});

describe("dedication types", () => {
  const recovery = { localizedTitles: { en: "Recovery", he: "לרפואה" }, sortOrder: 3 };

  test("are created, renamed and deleted together with the catalog", async () => {
    await assertSucceeds(saveType(administrator(), "recovery", recovery, { create: true }));
    const renamed = { ...recovery, localizedTitles: { en: "Healing" } };
    await assertSucceeds(saveType(administrator(), "recovery", renamed));
    await assertSucceeds(deleteType(administrator(), "recovery"));
  });

  test("cannot differ from their public copy or skip the catalog", async () => {
    await assertFails(saveType(administrator(), "recovery", recovery, { create: true, publish: null }));
    await assertFails(saveType(administrator(), "recovery", recovery, { create: true, bumpCatalog: false }));
    await assertFails(saveType(administrator(), "recovery", recovery, { create: true, publish: { ...recovery, sortOrder: 4 } }));
    await assertFails(administrator().doc("publishedDedicationTypes/memorial").delete());
  });

  test("refuse invalid titles and an archived type that stays active", async () => {
    await assertFails(saveType(administrator(), "recovery", { ...recovery, localizedTitles: {} }, { create: true }));
    await assertFails(saveType(administrator(), "recovery", { ...recovery, localizedTitles: { EN_us: "x" } }, { create: true }));
    const title = { localizedTitles: { en: "memorial", he: "סוג" }, sortOrder: 0 };
    await assertFails(saveType(administrator(), "memorial", { ...title, archivedAt: serverTimestamp() }, { publish: title }));
    await assertSucceeds(saveType(administrator(), "memorial", { ...title, isActive: false, archivedAt: serverTimestamp() }, { publish: title }));
  });

  test("cannot gain a reference while inactive", async () => {
    await arrange(async (firestore) => {
      await firestore.doc("dedicationTypes/success").update({ isActive: false });
    });
    const change = transaction(administrator(), draft);
    change.write(record({ status: "draft", draft: content("success"), published: null, revision: 4 }));
    change.countType("memorial", -1);
    change.countType("success", 1);
    await assertFails(change.batch.commit());
  });
});

describe("publication", () => {
  test("draft, archived and deleted content has no public copy", async () => {
    for (const id of [draft, archived, deleted]) {
      const change = transaction(administrator(), id);
      change.publish(record(), id);
      change.bumpRevision();
      await assertFails(change.batch.commit());
    }
  });

  test("withdrawing and deleting remove the public copy in the same write", async () => {
    for (const next of [
      record({ status: "unpublished", revision: 4 }),
      record({ status: "archived", revision: 4 }),
      record({ deletedAt: serverTimestamp(), revision: 4 }),
    ]) {
      const change = transaction(administrator(), published);
      change.write(next);
      change.bumpRevision();
      await assertFails(change.batch.commit());
    }
  });

  test("the public copy cannot be edited or gain private fields", async () => {
    const database = administrator();
    const path = `publishedApps/${appId}/dedications/${published}`;
    for (const changed of [{ isFeatured: false }, { status: "published" }]) {
      const batch = database.batch();
      batch.set(database.doc(path), { ...publicRecord(records[published]), publishedAt: serverTimestamp(), ...changed });
      batch.update(database.doc(`publishedApps/${appId}`), { revision: serverTimestamp() });
      await assertFails(batch.commit());
    }
    await assertFails(database.doc(path).delete());
  });

  test("publishing needs the default language", async () => {
    const withoutEnglish = content("memorial");
    delete withoutEnglish.translations.en;
    await arrange(async (firestore) => {
      await firestore.doc(`apps/${appId}/dedications/${draft}`).set(record({ status: "draft", draft: withoutEnglish, published: null }));
    });
    const next = record({ draft: withoutEnglish, revision: 4 });
    const change = transaction(administrator(), draft);
    change.write(next);
    change.publish(next, draft);
    change.bumpRevision();
    await assertFails(change.batch.commit());
  });

  test("a stale write, a skipped step and an unknown language are refused", async () => {
    const write = (id, next) => {
      const change = transaction(administrator(), id);
      change.write(next);
      return change.batch.commit();
    };
    const edited = content("memorial", "ב");
    const next = (revision) => record({ status: "draft", draft: edited, published: null, revision });
    await assertFails(write(draft, next(3)));
    await assertFails(write(draft, next(5)));
    await assertFails(write(draft, record({ status: "unpublished", published: null, revision: 4 })));
    const german = content("memorial");
    german.translations.de = german.translations.en;
    delete german.translations.ru;
    await assertFails(write(draft, record({ status: "draft", draft: german, published: null, revision: 4 })));
    await assertSucceeds(write(draft, next(4)));
  });

  test("a record is deleted permanently only after it was soft-deleted", async () => {
    const change = transaction(administrator(), draft);
    change.remove();
    change.countApp(3);
    change.countType("memorial", -1);
    await assertFails(change.batch.commit());

    const allowed = transaction(administrator(), deleted);
    allowed.remove();
    allowed.countApp(3);
    allowed.countType("memorial", -1);
    await assertSucceeds(allowed.batch.commit());
  });
});

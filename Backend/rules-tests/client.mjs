// Application and type transactions, written the way the client will send them.
import { serverTimestamp } from "firebase/firestore";
import { languages, presentation } from "./scenarios.mjs";

// Creates an application with its bundle reservation and, while active, its public document.
export function createApplication(database, {
  id = "app-two",
  bundleIdentifier = "com.example.app-two",
  isActive = true,
  reserve = true,
  reservationFields = {},
  publish = isActive,
  overrides = {},
} = {}) {
  const application = {
    supportedLanguages: languages,
    defaultLanguage: "en",
    presentation,
    name: "App two",
    bundleIdentifier,
    isActive,
    dedicationCount: 0,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  };
  const batch = database.batch();
  batch.set(database.doc(`apps/${id}`), application);
  if (reserve) {
    batch.set(database.doc(`bundleIdentifiers/${String(application.bundleIdentifier).toLowerCase()}`), { appId: id, ...reservationFields });
  }
  if (publish) {
    // The public document mirrors the application, so that only the application's own checks can refuse it.
    batch.set(database.doc(`publishedApps/${id}`), {
      supportedLanguages: application.supportedLanguages,
      defaultLanguage: application.defaultLanguage,
      presentation: application.presentation,
      schemaVersion: 2,
      revision: serverTimestamp(),
    });
  }
  return batch.commit();
}

// Creates or renames a type, together with its public copy and the catalog revision.
export function saveType(database, typeId, fields, { create = false, publish = fields, bumpCatalog = true } = {}) {
  const batch = database.batch();
  const path = database.doc(`dedicationTypes/${typeId}`);
  if (create) {
    batch.set(path, {
      isActive: true,
      referenceCount: 0,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...fields,
    });
  } else {
    batch.update(path, { updatedAt: serverTimestamp(), ...fields });
  }
  if (publish) {
    batch.set(database.doc(`publishedDedicationTypes/${typeId}`), { ...publish, schemaVersion: 2 });
  }
  if (bumpCatalog) {
    batch.set(database.doc("publishedCatalog/current"), { schemaVersion: 2, revision: serverTimestamp() });
  }
  return batch.commit();
}

export function deleteType(database, typeId) {
  const batch = database.batch();
  batch.delete(database.doc(`dedicationTypes/${typeId}`));
  batch.delete(database.doc(`publishedDedicationTypes/${typeId}`));
  batch.set(database.doc("publishedCatalog/current"), { schemaVersion: 2, revision: serverTimestamp() });
  return batch.commit();
}

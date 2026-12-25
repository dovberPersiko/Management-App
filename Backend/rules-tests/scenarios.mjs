// The heaviest dedication transactions of Schema V2, written the way the client will send them.
import { serverTimestamp } from "firebase/firestore";

export const appId = "app-one";
export const administratorId = "admin-user";
const fixedDate = new Date("2026-01-01T00:00:00Z");
// Five is the most the rules allow. measure.mjs can run with fewer to show what one language costs.
const languages = ["en", "he", "fr", "es", "ru"].slice(0, Number(process.env.LANGUAGES ?? 5));

// Longest allowed text in every language, so that validation costs as much as it can.
function content(typeId, marker = "א") {
  return {
    typeId,
    translations: Object.fromEntries(languages.map((language) => [language, {
      title: marker.repeat(200),
      name: marker.repeat(200),
      description: marker.repeat(2000),
    }])),
    isFeatured: true,
    placements: ["dedicationsScreen", "splash"],
    startDate: fixedDate,
    endDate: new Date("2027-01-01T00:00:00Z"),
  };
}

function record({ status = "published", draft = content("memorial"), published = draft, ...rest } = {}) {
  return {
    status,
    draft,
    ...(published === null ? {} : { published }),
    sortOrder: 0,
    revision: 3,
    createdAt: fixedDate,
    updatedAt: fixedDate,
    ...rest,
  };
}

function publicRecord(data) {
  return { ...data.published, schemaVersion: 2, sortOrder: data.sortOrder, publishedAt: fixedDate };
}

export const presentation = { showsTypeTitle: true, showsDescription: true };
export const bundleIdentifier = "com.example.app-one";

export async function seed(database, records) {
  await database.doc(`admins/${administratorId}`).set({ role: "administrator", isActive: true });
  const shared = { supportedLanguages: languages, defaultLanguage: "en", presentation };
  await database.doc(`apps/${appId}`).set({
    ...shared,
    name: "App one",
    bundleIdentifier,
    isActive: true,
    dedicationCount: Object.keys(records).length,
    createdAt: fixedDate,
    updatedAt: fixedDate,
  });
  await database.doc(`bundleIdentifiers/${bundleIdentifier}`).set({ appId });
  await database.doc(`publishedApps/${appId}`).set({ ...shared, schemaVersion: 2, revision: fixedDate });
  for (const [sortOrder, typeId] of ["memorial", "merit", "success"].entries()) {
    const title = { localizedTitles: { en: typeId, he: "סוג" }, sortOrder };
    await database.doc(`dedicationTypes/${typeId}`).set({
      ...title,
      isActive: true,
      referenceCount: 10,
      createdAt: fixedDate,
      updatedAt: fixedDate,
    });
    await database.doc(`publishedDedicationTypes/${typeId}`).set({ ...title, schemaVersion: 2 });
  }
  await database.doc("publishedCatalog/current").set({ schemaVersion: 2, revision: fixedDate });
  for (const [id, data] of Object.entries(records)) {
    await database.doc(`apps/${appId}/dedications/${id}`).set(data);
    if (data.status === "published" && !data.deletedAt) {
      await database.doc(`publishedApps/${appId}/dedications/${id}`).set(publicRecord(data));
    }
  }
}

// Builds one batch from the changes of a transaction.
function transaction(database, dedicationId) {
  const batch = database.batch();
  const reference = { appId, dedicationId };
  const recordPath = (id) => database.doc(`apps/${appId}/dedications/${id}`);
  const publicPath = (id) => database.doc(`publishedApps/${appId}/dedications/${id}`);
  return {
    batch,
    write(data, id = dedicationId) {
      batch.set(recordPath(id), { ...data, updatedAt: serverTimestamp() });
    },
    remove() {
      batch.delete(recordPath(dedicationId));
    },
    publish(data, id = dedicationId) {
      batch.set(publicPath(id), { ...publicRecord(data), publishedAt: serverTimestamp() });
    },
    withdraw() {
      batch.delete(publicPath(dedicationId));
    },
    bumpRevision() {
      batch.update(database.doc(`publishedApps/${appId}`), { revision: serverTimestamp() });
    },
    countType(typeId, delta) {
      batch.update(database.doc(`dedicationTypes/${typeId}`), {
        referenceCount: 10 + delta,
        lastReference: reference,
      });
    },
    countApp(count) {
      batch.update(database.doc(`apps/${appId}`), { dedicationCount: count, lastDedication: dedicationId });
    },
  };
}

const id = "dedication-one";

export const scenarios = {
  "create a draft": {
    records: {},
    build(database) {
      const change = transaction(database, id);
      change.write(record({
        status: "draft",
        published: null,
        revision: 0,
        createdAt: serverTimestamp(),
      }));
      change.countApp(1);
      change.countType("memorial", 1);
      return change.batch;
    },
  },
  "publish for the first time": {
    records: { [id]: record({ status: "draft", published: null }) },
    build(database) {
      const next = record({ revision: 4 });
      const change = transaction(database, id);
      change.write(next);
      change.publish(next);
      change.bumpRevision();
      return change.batch;
    },
  },
  "save a draft that changes the type of a published record": {
    records: { [id]: record({ draft: content("merit", "ב"), published: content("memorial") }) },
    build(database) {
      const change = transaction(database, id);
      change.write(record({ draft: content("success", "ג"), published: content("memorial"), revision: 4 }));
      change.countType("merit", -1);
      change.countType("success", 1);
      return change.batch;
    },
  },
  "publish a draft that changes the type": {
    records: { [id]: record({ draft: content("merit", "ב"), published: content("memorial") }) },
    build(database) {
      const next = record({ draft: content("merit", "ב"), revision: 4 });
      const change = transaction(database, id);
      change.write(next);
      change.publish(next);
      change.bumpRevision();
      change.countType("memorial", -1);
      return change.batch;
    },
  },
  "soft-delete a published record": {
    records: { [id]: record() },
    build(database) {
      const change = transaction(database, id);
      change.write(record({ revision: 4, deletedAt: serverTimestamp() }));
      change.withdraw();
      change.bumpRevision();
      return change.batch;
    },
  },
  "restore a soft-deleted record": {
    records: { [id]: record({ deletedAt: fixedDate }) },
    build(database) {
      const change = transaction(database, id);
      change.write(record({ status: "unpublished", revision: 4 }));
      return change.batch;
    },
  },
  "delete permanently a record that holds two types": {
    records: {
      [id]: record({
        status: "unpublished",
        draft: content("merit", "ב"),
        published: content("memorial"),
        deletedAt: fixedDate,
      }),
    },
    build(database) {
      const change = transaction(database, id);
      change.remove();
      change.countApp(0);
      change.countType("merit", -1);
      change.countType("memorial", -1);
      return change.batch;
    },
  },
  "move a published record": {
    records: { [id]: record() },
    build(database) {
      const next = record({ sortOrder: 512 });
      const change = transaction(database, id);
      change.write(next);
      change.publish(next);
      change.bumpRevision();
      return change.batch;
    },
  },
};

// Renumbering part of a list: each published record moves together with its public copy.
export function rebalance(size) {
  const ids = Array.from({ length: size }, (_, index) => `dedication-${index}`);
  return {
    records: Object.fromEntries(ids.map((each, index) => [each, record({ sortOrder: index })])),
    build(database) {
      const change = transaction(database, ids[0]);
      ids.forEach((each, index) => {
        const next = record({ sortOrder: 100_000 + index * 1024 });
        change.write(next, each);
        change.publish(next, each);
      });
      change.bumpRevision();
      return change.batch;
    },
  };
}

export { content, fixedDate, languages, publicRecord, record, transaction };

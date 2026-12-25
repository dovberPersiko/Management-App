// Every check of the V2 rules has a refused write here, next to a write that differs only in the
// checked value and succeeds.
import assert from "node:assert/strict";
import { after, before, beforeEach, describe, test } from "node:test";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import { serverTimestamp } from "firebase/firestore";
import { createApplication, saveType } from "./client.mjs";
import { environment } from "./environment.mjs";
import {
  administratorId,
  appId,
  content,
  fixedDate,
  languages,
  presentation,
  record,
  scenarios,
  seed,
  transaction,
} from "./scenarios.mjs";

let testEnvironment;
const published = "published-one";
const draft = "draft-one";
const deleted = "deleted-one";

const records = {
  [published]: record(),
  [draft]: record({ status: "draft", published: null }),
  [deleted]: record({ status: "published", deletedAt: fixedDate }),
};

before(async () => {
  testEnvironment = await environment();
});

beforeEach(async () => {
  await reset(records);
});

after(async () => {
  await testEnvironment.cleanup();
});

async function reset(values) {
  await testEnvironment.clearFirestore();
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await seed(context.firestore(), values);
  });
}

const administrator = () => testEnvironment.authenticatedContext(administratorId).firestore();
const long = (length) => "x".repeat(length);

describe("a new application", () => {
  // Valid as a language tag, but longer than the limit.
  const longTag = "en-abcde-fghij-klmno-pqrst-uvwxy-zabcd";
  const badTagAt = (index) => languages.map((language, i) => (i === index ? "EN_us" : language));
  const refused = {
    "a numeric name": { name: 5 },
    "an empty name": { name: "" },
    "a blank name": { name: "   " },
    "a name that is too long": { name: long(201) },
    "a bundle identifier without a dot": { bundleIdentifier: "example" },
    "a bundle identifier that is too long": { bundleIdentifier: `com.${long(252)}` },
    "no languages": { supportedLanguages: [] },
    "six languages": { supportedLanguages: [...languages, "de"] },
    "a repeated language": { supportedLanguages: ["en", "en"] },
    "a language tag that is too long": { supportedLanguages: ["en", longTag] },
    "a default language that is not supported": { defaultLanguage: "de" },
    "a numeric type title switch": { presentation: { ...presentation, showsTypeTitle: 1 } },
    "a numeric description switch": { presentation: { ...presentation, showsDescription: 1 } },
    "a featured limit of zero": { presentation: { ...presentation, featuredLimit: 0 } },
    "a featured limit of 21": { presentation: { ...presentation, featuredLimit: 21 } },
    "a fractional featured limit": { presentation: { ...presentation, featuredLimit: 2.5 } },
    "an unknown presentation field": { presentation: { ...presentation, theme: "dark" } },
    "an old creation date": { createdAt: fixedDate },
    "an old update date": { updatedAt: fixedDate },
    "a last dedication": { lastDedication: "x" },
    ...Object.fromEntries(languages.map((_, index) => [
      `an invalid language tag at position ${index}`,
      { supportedLanguages: badTagAt(index), defaultLanguage: badTagAt(index)[index === 0 ? 1 : 0] },
    ])),
  };

  test("is accepted with a featured limit", async () => {
    await assertSucceeds(createApplication(administrator(), { overrides: { presentation: { ...presentation, featuredLimit: 20 } } }));
  });

  for (const [name, overrides] of Object.entries(refused)) {
    test(`cannot have ${name}`, async () => {
      await assertFails(createApplication(administrator(), { overrides }));
    });
  }

  test("cannot have an unstable ID", async () => {
    await assertFails(createApplication(administrator(), { id: "-app" }));
  });
});

describe("an application edit", () => {
  function edit(fields, publicFields = {}) {
    const database = administrator();
    const batch = database.batch();
    batch.update(database.doc(`apps/${appId}`), { updatedAt: serverTimestamp(), ...fields });
    batch.update(database.doc(`publishedApps/${appId}`), { revision: serverTimestamp(), ...publicFields });
    return batch.commit();
  }

  test("changes the settings together with the public document", async () => {
    const changed = { presentation: { ...presentation, featuredLimit: 3 }, supportedLanguages: ["en", "he"] };
    await assertFails(edit({ presentation: changed.presentation }));
    await assertFails(edit({ supportedLanguages: changed.supportedLanguages }));
    await assertSucceeds(edit(changed, changed));
  });

  test("keeps the audit dates and the counter", async () => {
    await assertSucceeds(edit({ name: "Renamed" }));
    await assertFails(edit({ name: "" }));
    await assertFails(edit({ name: "Again", createdAt: serverTimestamp() }));
    await assertFails(edit({ name: "Again", updatedAt: fixedDate }));
    await assertFails(edit({ name: "Again", dedicationCount: 9 }));
    await assertFails(edit({ name: "Again", lastDedication: draft }));
  });

  test("changes the default language only while there are no dedications", async () => {
    await reset({});
    await assertFails(edit({ defaultLanguage: "he" }));
    await assertSucceeds(edit({ defaultLanguage: "he" }, { defaultLanguage: "he" }));
  });
});

describe("a dedication type", () => {
  const title = { localizedTitles: { en: "Recovery" }, sortOrder: 3 };
  const create = (fields, id = "recovery") => saveType(administrator(), id, fields, { create: true });
  const titled = (localizedTitles) => ({ ...title, localizedTitles });
  const refused = {
    "no titles": titled({}),
    "six titles": titled(Object.fromEntries([...languages, "de"].map((language) => [language, "x"]))),
    "a numeric title": titled({ en: 5 }),
    "a blank title": titled({ en: " " }),
    "a title that is too long": titled({ en: long(101) }),
    "a negative position": { ...title, sortOrder: -1 },
    "a fractional position": { ...title, sortOrder: 1.5 },
    "an unknown field": { ...title, color: "red" },
    ...Object.fromEntries(languages.map((_, index) => [
      `an invalid language tag at position ${index}`,
      titled(Object.fromEntries(languages.map((language, i) => [i === index ? `${language}_X` : language, "x"]))),
    ])),
  };

  test("is accepted when valid", async () => {
    await assertSucceeds(create(titled(Object.fromEntries(languages.map((language) => [language, long(100)])))));
  });

  for (const [name, fields] of Object.entries(refused)) {
    test(`cannot have ${name}`, async () => {
      await assertFails(create(fields));
    });
  }

  test("cannot have an unstable ID", async () => {
    await assertFails(create(title, "-recovery"));
  });

  test("keeps its audit dates and counter in an edit", async () => {
    const stored = { localizedTitles: { en: "memorial", he: "סוג" }, sortOrder: 0 };
    const edit = (fields) => saveType(administrator(), "memorial", { ...stored, ...fields }, { publish: stored });
    await assertSucceeds(edit({}));
    await assertFails(edit({ createdAt: serverTimestamp() }));
    await assertFails(edit({ referenceCount: 0 }));
    await assertFails(edit({ isActive: 1 }));
    await assertFails(edit({ isActive: false, archivedAt: "yesterday" }));
    await assertFails(edit({ isActive: false, archivedAt: fixedDate }));
  });

  test("keeps the archive date in a later edit", async () => {
    const stored = { localizedTitles: { en: "memorial", he: "סוג" }, sortOrder: 0 };
    const edit = (fields) => saveType(administrator(), "memorial", { ...stored, ...fields }, { publish: stored });
    await assertSucceeds(edit({ isActive: false, archivedAt: serverTimestamp() }));
    await assertSucceeds(edit({}));
  });
});

describe("dedication content", () => {
  function save(change) {
    const edited = content("memorial", "ב");
    change(edited);
    const transaction_ = transaction(administrator(), draft);
    transaction_.write(record({ status: "draft", draft: edited, published: null, revision: 4 }));
    return transaction_.batch.commit();
  }

  const refused = {
    "an unknown field": (value) => { value.note = "x"; },
    "a text switch for featured": (value) => { value.isFeatured = "yes"; },
    "placements that are not a list": (value) => { value.placements = "splash"; },
    "no placement": (value) => { value.placements = []; },
    "a repeated placement": (value) => { value.placements = ["splash", "splash"]; },
    "an unknown placement": (value) => { value.placements = ["home"]; },
    "a text start date": (value) => { value.startDate = "today"; delete value.endDate; },
    "a text end date": (value) => { value.endDate = "today"; delete value.startDate; },
    "an end that is not after its start": (value) => { value.endDate = value.startDate; },
    "no translations": (value) => { value.translations = {}; },
    "no title": (value) => { delete value.translations.en.title; },
    "no name": (value) => { delete value.translations.en.name; },
    "an unknown translation field": (value) => { value.translations.en.note = "x"; },
    ...Object.fromEntries(languages.flatMap((language) => [
      [`a blank ${language} title`, (value) => { value.translations[language].title = " "; }],
      [`a ${language} title that is too long`, (value) => { value.translations[language].title = long(201); }],
    ])),
    "a blank name": (value) => { value.translations.en.name = " "; },
    "a name that is too long": (value) => { value.translations.en.name = long(201); },
    "a blank description": (value) => { value.translations.en.description = " "; },
    "a description that is too long": (value) => { value.translations.en.description = long(2001); },
  };

  test("is accepted without the optional fields", async () => {
    await assertSucceeds(save((value) => {
      delete value.startDate;
      delete value.endDate;
      for (const language of languages) delete value.translations[language].description;
    }));
  });

  for (const [name, change] of Object.entries(refused)) {
    test(`cannot have ${name}`, async () => {
      await assertFails(save(change));
    });
  }
});

describe("a dedication record", () => {
  const edited = () => content("memorial", "ב");
  const saved = (fields = {}) => record({ status: "draft", draft: edited(), published: null, revision: 4, ...fields });

  function write(id, next) {
    const change = transaction(administrator(), id);
    change.write(next);
    return change.batch.commit();
  }

  // Writes the record exactly as given, without the server time that write() adds.
  function writeRaw(id, next) {
    return administrator().doc(`apps/${appId}/dedications/${id}`).set(next);
  }

  test("is saved with the server time and nothing extra", async () => {
    await assertFails(writeRaw(draft, saved({ updatedAt: fixedDate })));
    await assertFails(write(draft, saved({ note: "x" })));
    await assertFails(write(draft, saved({ createdAt: new Date("2025-01-01T00:00:00Z") })));
    await assertFails(write(draft, saved({ sortOrder: 5 })));
    await assertSucceeds(write(draft, saved()));
  });

  test("moves to a whole, nonnegative position only", async () => {
    const moved = (sortOrder, fields = {}) => record({ status: "draft", published: null, sortOrder, ...fields });
    await assertFails(write(draft, moved(-1)));
    await assertFails(write(draft, moved(1.5)));
    await assertFails(write(draft, moved("1")));
    await assertFails(writeRaw(draft, moved(2)));
    await assertFails(write(deleted, record({ deletedAt: fixedDate, sortOrder: 2 })));
    await assertSucceeds(write(draft, moved(2)));
  });

  test("cannot be edited while it is deleted", async () => {
    await assertFails(write(deleted, record({ deletedAt: fixedDate, draft: edited(), published: content("memorial"), revision: 4 })));
  });

  test("is soft-deleted and restored without other changes", async () => {
    const stored = record({ status: "draft", published: null, revision: 4 });
    await assertFails(write(draft, { ...stored, deletedAt: fixedDate }));
    await assertFails(write(draft, { ...stored, deletedAt: serverTimestamp(), draft: edited() }));
    await assertFails(write(draft, { ...stored, deletedAt: serverTimestamp(), status: "archived" }));
    await assertFails(write(deleted, record({ revision: 4 })));
    await assertSucceeds(write(deleted, record({ status: "unpublished", revision: 4 })));
    await assertSucceeds(write(draft, { ...stored, deletedAt: serverTimestamp() }));
  });

  test("starts as a draft at revision zero under a stable ID", async () => {
    const create = (fields, id = "new-one", counted = id) => {
      const change = transaction(administrator(), id);
      change.write(record({ status: "draft", published: null, revision: 0, createdAt: serverTimestamp(), ...fields }));
      change.countApp(4);
      change.countType("memorial", 1);
      if (counted !== id) {
        change.batch.update(administrator().doc(`apps/${appId}`), { lastDedication: counted });
      }
      return change.batch.commit();
    };
    await assertFails(create({ revision: 1 }));
    await assertFails(create({ createdAt: fixedDate }));
    await assertFails(create({ status: "archived" }));
    await assertFails(create({ published: content("memorial") }));
    await assertFails(create({ deletedAt: serverTimestamp() }));
    await assertFails(create({ draft: { ...content("memorial"), placements: [] } }));
    await assertFails(create({}, "-new"));
    await assertSucceeds(create({}));
  });

  test("names itself in the counters it changes", async () => {
    const create = ({ lastDedication = "new-one", typeReference = "new-one" }) => {
      const database = administrator();
      const batch = database.batch();
      batch.set(database.doc(`apps/${appId}/dedications/new-one`), record({
        status: "draft", published: null, revision: 0, createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
      }));
      batch.update(database.doc(`apps/${appId}`), { dedicationCount: 4, lastDedication });
      batch.update(database.doc("dedicationTypes/memorial"), {
        referenceCount: 11, lastReference: { appId, dedicationId: typeReference },
      });
      return batch.commit();
    };
    await assertFails(create({ lastDedication: draft }));
    await assertFails(create({ typeReference: draft }));
    await assertSucceeds(create({}));
  });

  test("is counted on its own, not together with another record", async () => {
    const database = administrator();
    const batch = database.batch();
    for (const [id, typeId] of [["new-one", "memorial"], ["new-two", "merit"]]) {
      batch.set(database.doc(`apps/${appId}/dedications/${id}`), record({
        status: "draft", draft: content(typeId), published: null, revision: 0,
        createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
      }));
      batch.update(database.doc(`dedicationTypes/${typeId}`), {
        referenceCount: 11, lastReference: { appId, dedicationId: id },
      });
    }
    batch.update(database.doc(`apps/${appId}`), { dedicationCount: 4, lastDedication: "new-one" });
    await assertFails(batch.commit());
  });

  // Two records that take the same type need two increments, so one batch can name only one of them.
  test("takes a type reference on its own, not together with another record", async () => {
    await reset({
      [draft]: record({ status: "draft", published: null }),
      "draft-two": record({ status: "draft", published: null }),
    });
    const database = administrator();
    const batch = database.batch();
    for (const id of [draft, "draft-two"]) {
      batch.set(database.doc(`apps/${appId}/dedications/${id}`), record({
        status: "draft", draft: content("merit"), published: null, revision: 4, updatedAt: serverTimestamp(),
      }));
    }
    batch.update(database.doc("dedicationTypes/merit"), {
      referenceCount: 11, lastReference: { appId, dedicationId: draft },
    });
    batch.update(database.doc("dedicationTypes/memorial"), {
      referenceCount: 9, lastReference: { appId, dedicationId: draft },
    });
    await assertFails(batch.commit());
  });

  test("is not restored and edited in one step", async () => {
    await reset({ [deleted]: record({ status: "draft", published: null, deletedAt: fixedDate }) });
    await assertFails(write(deleted, saved()));
  });

  test("is not edited and published in one step", async () => {
    // Short text, so that the refusal cannot come from the limit on expressions.
    const short = { typeId: "merit", translations: { en: { title: "a", name: "b" } }, isFeatured: false, placements: ["splash"] };
    const next = record({ draft: short, revision: 4 });
    const change = transaction(administrator(), published);
    change.write(next);
    change.publish(next);
    change.bumpRevision();
    // Releasing only the old type is what the counting would accept, and it would lose the new one.
    change.countType("memorial", -1);
    await assertFails(change.batch.commit());
  });

  test("publishes exactly the saved draft", async () => {
    const publish = (next) => {
      const change = transaction(administrator(), draft);
      change.write(next);
      change.publish(next);
      change.bumpRevision();
      return change.batch.commit();
    };
    await assertFails(publish(record({ draft: content("memorial"), published: edited(), revision: 4 })));
    await assertFails(publish(record({ draft: edited(), revision: 4 })));
    await assertSucceeds(publish(record({ revision: 4 })));
  });

  test("has a public copy with the current version and position", async () => {
    for (const changed of [{ schemaVersion: 1 }, { sortOrder: 7 }, { publishedAt: fixedDate }, {}]) {
      await reset(records);
      const next = record({ revision: 4 });
      const database = administrator();
      const change = transaction(database, draft);
      change.write(next);
      change.batch.set(database.doc(`publishedApps/${appId}/dedications/${draft}`), {
        ...next.published, schemaVersion: 2, sortOrder: next.sortOrder, publishedAt: serverTimestamp(), ...changed,
      });
      change.bumpRevision();
      const result = change.batch.commit();
      await (Object.keys(changed).length === 0 ? assertSucceeds(result) : assertFails(result));
    }
  });

  test("releases the old type when a draft replaces one that differs from the published type", async () => {
    await reset({ [published]: record({ draft: content("merit", "ב"), published: content("memorial") }) });
    const change = (release) => {
      const value = transaction(administrator(), published);
      value.write(record({ draft: content("success", "ג"), published: content("memorial"), revision: 4 }));
      value.countType("success", 1);
      if (release) value.countType("merit", -1);
      return value.batch.commit();
    };
    await assertFails(change(false));
    await assertSucceeds(change(true));
  });

  test("releases the published type when publishing replaces it", async () => {
    await reset({ [published]: record({ draft: content("merit", "ב"), published: content("memorial") }) });
    const publish = (release) => {
      const next = record({ draft: content("merit", "ב"), revision: 4 });
      const value = transaction(administrator(), published);
      value.write(next);
      value.publish(next);
      value.bumpRevision();
      if (release) value.countType("memorial", -1);
      return value.batch.commit();
    };
    await assertFails(publish(false));
    await assertSucceeds(publish(true));
  });
});

describe("every dedication transaction", () => {
  const outsiders = {
    "an anonymous reader": () => testEnvironment.unauthenticatedContext(),
    "a signed-in user without a grant": () => testEnvironment.authenticatedContext("ordinary-user"),
    "a revoked administrator": () => testEnvironment.authenticatedContext("revoked-user"),
  };

  for (const [name, scenario] of Object.entries(scenarios)) {
    test(`is refused to everyone but an administrator: ${name}`, async () => {
      await reset(scenario.records);
      await testEnvironment.withSecurityRulesDisabled(async (context) => {
        await context.firestore().doc("admins/revoked-user").set({ role: "administrator", isActive: false });
      });
      for (const outsider of Object.values(outsiders)) {
        await assertFails(scenario.build(outsider().firestore()).commit());
      }
      await assertSucceeds(scenario.build(administrator()).commit());
    });
  }
});

// Writes that are checked on their own, without a private change next to them.
describe("a public document", () => {
  const gate = `publishedApps/${appId}`;
  const catalog = "publishedCatalog/current";
  const publicType = "publishedDedicationTypes/memorial";
  const publicCopy = `${gate}/dedications/${published}`;
  const stranger = () => testEnvironment.authenticatedContext("ordinary-user").firestore();

  async function arrange(change) {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await change(context.firestore());
    });
  }

  function application(database, fields = {}) {
    return database.doc(gate).set({
      schemaVersion: 2,
      supportedLanguages: languages,
      defaultLanguage: "en",
      presentation,
      revision: serverTimestamp(),
      ...fields,
    });
  }

  test("of an application mirrors it", async () => {
    await assertFails(application(stranger()));
    for (const fields of [
      { schemaVersion: 1 },
      { supportedLanguages: ["en"] },
      { defaultLanguage: "he" },
      { presentation: { ...presentation, showsDescription: false } },
      { revision: fixedDate },
      { bundleIdentifier: "com.example.app-one" },
    ]) {
      await assertFails(application(administrator(), fields));
    }
    await assertSucceeds(application(administrator()));
  });

  test("of an inactive application does not exist", async () => {
    await arrange(async (database) => {
      await database.doc(`apps/${appId}`).update({ isActive: false });
      await database.doc(gate).delete();
    });
    await assertFails(application(administrator()));
  });

  test("for the catalog carries only the server time", async () => {
    const write = (database, fields = {}) =>
      database.doc(catalog).set({ schemaVersion: 2, revision: serverTimestamp(), ...fields });
    await assertFails(write(stranger()));
    await assertFails(write(administrator(), { schemaVersion: 1 }));
    await assertFails(write(administrator(), { revision: fixedDate }));
    await assertFails(write(administrator(), { note: "x" }));
    await assertSucceeds(write(administrator()));
  });

  test("of a type has the public fields only, and stays while the type does", async () => {
    const write = (database, fields = {}) => {
      const batch = database.batch();
      batch.set(database.doc(publicType), {
        schemaVersion: 2, localizedTitles: { en: "memorial", he: "סוג" }, sortOrder: 0, ...fields,
      });
      batch.set(database.doc(catalog), { schemaVersion: 2, revision: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(write(administrator(), { schemaVersion: 1 }));
    await assertFails(write(administrator(), { referenceCount: 10 }));
    await assertFails(write(administrator(), { sortOrder: 4 }));
    await assertFails(write(administrator(), { localizedTitles: { en: "other" } }));
    await assertSucceeds(write(administrator()));

    const database = administrator();
    const removal = database.batch();
    removal.delete(database.doc(publicType));
    removal.set(database.doc(catalog), { schemaVersion: 2, revision: serverTimestamp() });
    await assertFails(removal.commit());
  });

  test("of a removed type goes away together with a catalog change", async () => {
    await arrange(async (database) => {
      await database.doc("dedicationTypes/memorial").delete();
    });
    const remove = (context, bumpCatalog) => {
      const database = context();
      const batch = database.batch();
      batch.delete(database.doc(publicType));
      if (bumpCatalog) batch.set(database.doc(catalog), { schemaVersion: 2, revision: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(remove(stranger, true));
    await assertFails(remove(administrator, false));
    await assertSucceeds(remove(administrator, true));
  });

  test("of a dedication is rewritten only with a new revision", async () => {
    const write = (context, bumpRevision) => {
      const database = context();
      const batch = database.batch();
      batch.set(database.doc(publicCopy), {
        ...record().published, schemaVersion: 2, sortOrder: 0, publishedAt: serverTimestamp(),
      });
      if (bumpRevision) batch.update(database.doc(gate), { revision: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(write(stranger, false));
    await assertFails(write(administrator, false));
    await assertSucceeds(write(administrator, true));
  });

  test("left over from a hidden record is removed only with a new revision", async () => {
    await arrange(async (database) => {
      await database.doc(`apps/${appId}/dedications/${published}`).update({ status: "unpublished" });
    });
    const remove = (context, bumpRevision) => {
      const database = context();
      const batch = database.batch();
      batch.delete(database.doc(publicCopy));
      if (bumpRevision) batch.update(database.doc(gate), { revision: serverTimestamp() });
      return batch.commit();
    };
    await assertFails(remove(stranger, true));
    await assertFails(remove(administrator, false));
    await assertSucceeds(remove(administrator, true));
  });

  test("of a dedication is written only by an administrator while the application is inactive", async () => {
    await arrange(async (database) => {
      await database.doc(`apps/${appId}`).update({ isActive: false });
      await database.doc(gate).delete();
    });
    const write = (database) => database.doc(publicCopy).set({
      ...record().published, schemaVersion: 2, sortOrder: 0, publishedAt: serverTimestamp(),
    });
    await assertFails(write(stranger()));
    await assertSucceeds(write(administrator()));
    await arrange(async (database) => {
      await database.doc(`apps/${appId}/dedications/${published}`).update({ status: "unpublished" });
    });
    await assertFails(stranger().doc(publicCopy).delete());
    await assertSucceeds(administrator().doc(publicCopy).delete());
  });

  test("of a visible record cannot be removed", async () => {
    const database = administrator();
    const batch = database.batch();
    batch.delete(database.doc(publicCopy));
    batch.update(database.doc(gate), { revision: serverTimestamp() });
    await assertFails(batch.commit());
  });
});

describe("each part of a change", () => {
  test("is required when an empty application is deleted", async () => {
    await reset({});
    const remove = ({ publicDocument = true, reservation = true }) => {
      const database = administrator();
      const batch = database.batch();
      batch.delete(database.doc(`apps/${appId}`));
      if (publicDocument) batch.delete(database.doc(`publishedApps/${appId}`));
      if (reservation) batch.delete(database.doc("bundleIdentifiers/com.example.app-one"));
      return batch.commit();
    };
    await assertFails(remove({ publicDocument: false }));
    await assertFails(remove({ reservation: false }));
    await assertSucceeds(remove({}));
  });

  test("is required when an inactive application is renamed by someone else", async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc(`apps/${appId}`).update({ isActive: false });
      await context.firestore().doc(`publishedApps/${appId}`).delete();
    });
    const rename = (database) =>
      database.doc(`apps/${appId}`).update({ name: "Renamed", updatedAt: serverTimestamp() });
    await assertFails(rename(testEnvironment.authenticatedContext("ordinary-user").firestore()));
    await assertSucceeds(rename(administrator()));
  });

  test("is required when a dedication is created", async () => {
    const create = ({ countApp = true, countType = true, fields = {} }) => {
      const change = transaction(administrator(), "new-one");
      change.write(record({ status: "draft", published: null, revision: 0, createdAt: serverTimestamp(), ...fields }));
      if (countApp) change.countApp(4);
      if (countType) change.countType("memorial", 1);
      return change.batch.commit();
    };
    await assertFails(create({ countApp: false }));
    await assertFails(create({ countType: false }));
    await assertFails(create({ fields: { note: "x" } }));
    await assertFails(create({ fields: { sortOrder: -1 } }));
    await assertSucceeds(create({}));
  });

  test("is required when a record is deleted permanently", async () => {
    const stored = record({
      status: "unpublished", draft: content("merit"), published: content("memorial"), deletedAt: fixedDate,
    });
    const remove = ({ countApp = true, released = ["merit", "memorial"] }) => {
      const change = transaction(administrator(), deleted);
      change.remove();
      if (countApp) change.countApp(0);
      for (const typeId of released) change.countType(typeId, -1);
      return change.batch.commit();
    };
    await reset({ [deleted]: stored });
    await assertFails(remove({ countApp: false }));
    await assertFails(remove({ released: ["memorial"] }));
    await assertFails(remove({ released: ["merit"] }));
    await assertSucceeds(remove({}));
  });

  test("has no extra field in a bundle reservation", async () => {
    await assertFails(createApplication(administrator(), { reservationFields: { note: "x" } }));
  });

  test("is required when a type is created or edited", async () => {
    const title = { localizedTitles: { en: "Recovery" }, sortOrder: 3 };
    const create = (fields) =>
      saveType(administrator(), "recovery", { ...title, ...fields }, { create: true, publish: title });
    await assertFails(create({ createdAt: fixedDate }));
    await assertFails(create({ updatedAt: fixedDate }));
    await assertFails(create({ referenceCount: 5 }));
    await assertFails(create({ lastReference: { appId, dedicationId: draft } }));
    await assertFails(create({ isActive: false, archivedAt: fixedDate }));
    await assertSucceeds(create({}));
    await assertFails(saveType(administrator(), "recovery", { ...title, updatedAt: fixedDate }, { publish: title }));
  });

  test("is required when a type is deleted", async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc("dedicationTypes/success").update({ referenceCount: 0 });
    });
    const remove = ({ publicCopy = true, catalog = true }) => {
      const database = administrator();
      const batch = database.batch();
      batch.delete(database.doc("dedicationTypes/success"));
      if (publicCopy) batch.delete(database.doc("publishedDedicationTypes/success"));
      if (catalog) {
        batch.set(database.doc("publishedCatalog/current"), { schemaVersion: 2, revision: serverTimestamp() });
      }
      return batch.commit();
    };
    await assertFails(remove({ publicCopy: false }));
    await assertFails(remove({ catalog: false }));
    await assertSucceeds(remove({}));
  });
});

// The JavaScript client sends every whole number as an integer, so a fractional type needs REST.
describe("a counter", () => {
  const projectId = process.env.GCLOUD_PROJECT ?? "demo-dedications-local";
  const root = `projects/${projectId}/databases/(default)/documents`;
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

  // The emulator accepts unsigned tokens.
  function token() {
    const now = Math.floor(Date.now() / 1000);
    const claims = {
      sub: administratorId,
      user_id: administratorId,
      aud: projectId,
      iss: `https://securetoken.google.com/${projectId}`,
      iat: now,
      exp: now + 600,
    };
    return `${encode({ alg: "none", typ: "JWT" })}.${encode(claims)}.`;
  }

  // Permanently deletes the soft-deleted record, sending both new counts with the given types.
  async function remove({ appCount = "integerValue", typeCount = "integerValue" }) {
    const update = (path, fields) => ({
      update: { name: `${root}/${path}`, fields },
      updateMask: { fieldPaths: Object.keys(fields) },
    });
    const reference = { appId: { stringValue: appId }, dedicationId: { stringValue: deleted } };
    const response = await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/${root}:commit`, {
      method: "POST",
      headers: { authorization: `Bearer ${token()}`, "content-type": "application/json" },
      body: JSON.stringify({
        writes: [
          { delete: `${root}/apps/${appId}/dedications/${deleted}` },
          update(`apps/${appId}`, { dedicationCount: { [appCount]: 2 }, lastDedication: { stringValue: deleted } }),
          update("dedicationTypes/memorial", {
            referenceCount: { [typeCount]: 9 },
            lastReference: { mapValue: { fields: reference } },
          }),
        ],
      }),
    });
    return response.status;
  }

  test("is an integer", async () => {
    assert.equal(await remove({ appCount: "doubleValue" }), 403);
    assert.equal(await remove({ typeCount: "doubleValue" }), 403);
    assert.equal(await remove({}), 200);
  });
});

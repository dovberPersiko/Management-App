// Shows that every planned dedication transaction fits the Security Rules limits (TASK-06).
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import { environment } from "./environment.mjs";
import { administratorId, content, rebalance, record, scenarios, seed, transaction } from "./scenarios.mjs";

// (20 reads per batch - the administrator grant and the public parent) / 2 reads per record, less one.
export const rebalanceChunk = 8;
let testEnvironment;

before(async () => {
  testEnvironment = await environment();
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
});

after(async () => {
  await testEnvironment.cleanup();
});

async function run(scenario) {
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await seed(context.firestore(), scenario.records);
  });
  const database = testEnvironment.authenticatedContext(administratorId).firestore();
  return scenario.build(database).commit();
}

for (const [name, scenario] of Object.entries(scenarios)) {
  test(`the rules accept: ${name}`, async () => {
    await assertSucceeds(run(scenario));
  });
}

test(`the rules accept renumbering ${rebalanceChunk} published records at once`, async () => {
  await assertSucceeds(run(rebalance(rebalanceChunk)));
});

test("a type counter cannot change without its record", async () => {
  await assertFails(run({
    records: {},
    build(database) {
      const change = transaction(database, "dedication-one");
      change.countType("memorial", 1);
      return change.batch;
    },
  }));
});

test("a record cannot start using a type without counting it", async () => {
  await assertFails(run({
    records: { "dedication-one": record({ draft: content("merit"), published: content("memorial") }) },
    build(database) {
      const change = transaction(database, "dedication-one");
      change.write(record({ draft: content("success"), published: content("memorial"), revision: 4 }));
      change.countType("merit", -1);
      return change.batch;
    },
  }));
});

test("two records cannot share one counter step", async () => {
  await assertFails(run({
    records: {},
    build(database) {
      const change = transaction(database, "dedication-one");
      for (const each of ["dedication-one", "dedication-two"]) {
        change.write(record({ status: "draft", published: null, revision: 0 }), each);
      }
      change.countApp(1);
      change.countType("memorial", 1);
      return change.batch;
    },
  }));
});

test("the public copy cannot differ from the published version", async () => {
  await assertFails(run({
    records: { "dedication-one": record({ status: "draft", published: null }) },
    build(database) {
      const next = record({ revision: 4 });
      const change = transaction(database, "dedication-one");
      change.write(next);
      change.publish({ ...next, published: content("memorial", "ז") });
      change.bumpRevision();
      return change.batch;
    },
  }));
});

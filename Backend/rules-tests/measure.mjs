// Prints how much room each transaction has left under the Security Rules limits:
//   make firebase-measure-schema
import { environment, schemaRules } from "./environment.mjs";
import { administratorId, rebalance, scenarios, seed } from "./scenarios.mjs";

// The emulator counts the comparison below, with the && that joins it, as five expressions.
const expressionsPerTerm = 5;
const rules = await schemaRules();

function withPadding(definition) {
  if (!rules.includes("/* padding */")) throw new Error("The rules have no padding marker.");
  return rules
    .replaceAll("/* padding */", "&& padding()")
    .replace("match /databases/{database}/documents {", (start) => `${start}\n${definition}`);
}

function expressionPadding(terms) {
  const chunks = [];
  for (let left = terms; left > 0; left -= 40) chunks.push(Math.min(left, 40));
  const helpers = chunks.map((size, index) =>
    `function padding${index}() { return ${Array(size).fill("1 == 1").join(" && ")}; }`);
  const calls = chunks.map((_, index) => `padding${index}()`).join(" && ") || "true";
  return `${helpers.join("\n")}\nfunction padding() { return ${calls}; }`;
}

function accessPadding(count) {
  const reads = Array.from({ length: count }, (_, index) =>
    `!exists(/databases/$(database)/documents/padding/p${index})`);
  return `function padding() { return ${reads.join(" && ") || "true"}; }`;
}

async function passes(scenario, source) {
  const testEnvironment = await environment(source);
  try {
    await testEnvironment.clearFirestore();
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await seed(context.firestore(), scenario.records);
    });
    const database = testEnvironment.authenticatedContext(administratorId).firestore();
    await scenario.build(database).commit();
    return true;
  } catch (error) {
    if (error.code !== "permission-denied") throw error;
    return false;
  } finally {
    await testEnvironment.cleanup();
  }
}

// The largest value in 0...limit that still passes, or -1 when the scenario fails without padding.
async function largest(limit, check) {
  if (!await check(0)) return -1;
  let low = 0;
  let high = limit;
  while (low < high) {
    const middle = Math.ceil((low + high) / 2);
    if (await check(middle)) low = middle;
    else high = middle - 1;
  }
  return low;
}

console.log("| Transaction | Expressions left (of 1,000) | Document reads left |");
console.log("| --- | --- | --- |");
for (const [name, scenario] of Object.entries(scenarios)) {
  const terms = await largest(199, (value) => passes(scenario, withPadding(expressionPadding(value))));
  const reads = await largest(20, (value) => passes(scenario, withPadding(accessPadding(value))));
  console.log(`| ${name} | ${terms < 0 ? "over the limit" : terms * expressionsPerTerm} | ${reads < 0 ? "over the limit" : reads} |`);
}
const chunk = await largest(60, (value) => passes(rebalance(Math.max(value, 1)), rules));
console.log(`Largest renumbering batch: ${chunk} published records.`);

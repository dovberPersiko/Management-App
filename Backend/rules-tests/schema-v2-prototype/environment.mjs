import { readFile } from "node:fs/promises";
import { initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { requireDemoProject } from "../../demo-project.mjs";

const projectId = requireDemoProject(process.env.GCLOUD_PROJECT ?? "demo-dedications-local");

export async function prototypeRules() {
  return readFile(new URL("./dedications.rules", import.meta.url), "utf8");
}

export async function environment(rules) {
  return initializeTestEnvironment({
    projectId,
    firestore: { rules: rules ?? await prototypeRules() },
  });
}

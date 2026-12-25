// The only Firebase project that tests and the seed script may touch. A "demo-" project has no
// live resources.
export const demoProjectId = "demo-dedications-local";

export function requireDemoProject(projectId) {
    if (projectId !== demoProjectId) {
        throw new Error(`Refusing to use a project other than ${demoProjectId}: ${projectId}`);
    }
    return projectId;
}

import Testing

@testable import DedicationsData

struct FirebaseBackendEnvironmentTests {
    @Test
    func debugBuildUsesEmulatorsByDefault() {
        let environment = FirebaseBackendEnvironment.resolve(
            buildKind: .debug, processEnvironment: [:])

        #expect(environment == .emulators())
    }

    @Test
    func debugBuildCanOptIntoItsBundledConfiguration() {
        let environment = FirebaseBackendEnvironment.resolve(
            buildKind: .debug,
            processEnvironment: ["DEDICATIONS_USE_CONFIGURED_FIREBASE": "1"])

        #expect(environment == .configuredProject)
    }

    @Test(arguments: [AdminBuildKind.staging, .production])
    func releasedBuildsIgnoreTheDebugOverride(buildKind: AdminBuildKind) {
        let environment = FirebaseBackendEnvironment.resolve(
            buildKind: buildKind,
            processEnvironment: ["DEDICATIONS_USE_CONFIGURED_FIREBASE": "0"])

        #expect(environment == .configuredProject)
    }
}

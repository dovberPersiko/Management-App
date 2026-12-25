/// Selects the Firebase services used by the administration application.
public enum FirebaseBackendEnvironment: Equatable, Sendable {
    /// The project the emulators serve. A `demo-` project has no live resources.
    public static let emulatorProjectID = "demo-dedications-local"

    /// Uses the configured Firebase project.
    case configuredProject
    /// Uses local Authentication and Firestore emulators.
    case emulators(host: String = "127.0.0.1", authPort: Int = 9099, firestorePort: Int = 8080)

    /// Selects the backend for a build. Only Debug builds use the emulators, and only they
    /// can be switched to their bundled configuration, which is always the staging one.
    public static func resolve(
        buildKind: AdminBuildKind,
        processEnvironment: [String: String]
    ) -> FirebaseBackendEnvironment {
        switch buildKind {
        case .debug:
            processEnvironment["DEDICATIONS_USE_CONFIGURED_FIREBASE"] == "1"
                ? .configuredProject : .emulators()
        case .staging, .production:
            .configuredProject
        }
    }
}

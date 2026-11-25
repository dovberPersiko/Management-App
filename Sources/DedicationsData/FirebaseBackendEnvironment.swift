/// Selects the Firebase services used by the administration application.
public enum FirebaseBackendEnvironment: Equatable, Sendable {
    /// Uses the configured Firebase project.
    case configuredProject
    /// Uses local Authentication and Firestore emulators.
    case emulators(host: String = "127.0.0.1", authPort: Int = 9099, firestorePort: Int = 8080)
}

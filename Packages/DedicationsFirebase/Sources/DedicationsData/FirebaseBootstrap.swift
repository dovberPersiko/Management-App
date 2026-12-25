@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseCore
@preconcurrency import FirebaseFirestore

/// Configures Firebase once at the application composition root.
@MainActor
public enum FirebaseBootstrap {
    /// Configures the default Firebase app and optionally redirects services to local emulators.
    public static func configure(environment: FirebaseBackendEnvironment) {
        if FirebaseApp.app() == nil {
            switch environment {
            case .configuredProject:
                FirebaseApp.configure()
            case .emulators:
                let options = FirebaseOptions(
                    googleAppID: "1:1234567890:ios:deadbeefdeadbeef",
                    gcmSenderID: "1234567890"
                )
                options.apiKey = "demo-api-key"
                options.projectID = FirebaseBackendEnvironment.emulatorProjectID
                FirebaseApp.configure(options: options)
            }
        }

        guard case let .emulators(host, authPort, firestorePort) = environment else {
            return
        }

        Auth.auth().useEmulator(withHost: host, port: authPort)
        let firestore = Firestore.firestore()
        firestore.useEmulator(withHost: host, port: firestorePort)
        let settings = firestore.settings
        settings.isSSLEnabled = false
        firestore.settings = settings
    }
}

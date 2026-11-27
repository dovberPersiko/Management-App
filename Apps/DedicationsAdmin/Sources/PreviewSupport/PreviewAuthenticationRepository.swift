import DedicationsDomain

#if DEBUG
    actor PreviewAuthenticationRepository: AuthenticationRepository {
        func currentSession() async throws -> AuthenticationSession? {
            nil
        }

        func signIn(email: String, password: String) async throws -> AuthenticationSession {
            try AuthenticationSession(
                id: "preview-admin",
                email: email.isEmpty ? "admin@example.com" : email,
                displayName: "Preview Administrator"
            )
        }

        func signOut() async throws {}
    }
#endif

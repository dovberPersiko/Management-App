import DedicationsDomain

#if DEBUG
    actor PreviewAuthenticationRepository: AuthenticationStateObserving {
        private let isSignedIn: Bool

        init(isSignedIn: Bool = false) {
            self.isSignedIn = isSignedIn
        }

        func currentSession() async throws -> AuthenticationSession? {
            isSignedIn ? try await signIn(email: "", password: "") : nil
        }

        func signIn(email: String, password: String) async throws -> AuthenticationSession {
            try AuthenticationSession(
                id: "preview-admin",
                email: email.isEmpty ? "admin@example.com" : email,
                displayName: "Preview Administrator"
            )
        }

        func signOut() async throws {}

        func authenticationStates() -> AsyncStream<AuthenticationState> {
            // A signed-in preview never changes, so it reports nothing.
            let isSignedIn = isSignedIn
            return AsyncStream { continuation in
                if !isSignedIn {
                    continuation.yield(.signedOut(reason: nil))
                }
            }
        }
    }
#endif

#if DEBUG
    import DedicationsDomain

    /// The sign-in outcomes that UI tests need, without a backend.
    ///
    /// Any email signs in with `correct-password`, except `guest@example.com`, which stands for
    /// an account that has no administrator grant.
    actor UITestAuthenticationRepository: AuthenticationStateObserving {
        private var isSignedIn: Bool
        private var isOffline: Bool

        init(isSignedIn: Bool, isOfflineAtFirst: Bool) {
            self.isSignedIn = isSignedIn
            isOffline = isOfflineAtFirst
        }

        func currentSession() async throws -> AuthenticationSession? {
            if isOffline {
                isOffline = false
                throw AuthenticationError.unavailable
            }
            return isSignedIn ? try makeSession(email: "admin@example.com") : nil
        }

        func signIn(email: String, password: String) async throws -> AuthenticationSession {
            guard password == "correct-password" else {
                throw AuthenticationError.invalidCredentials
            }
            guard email != "guest@example.com" else {
                throw AuthenticationError.notAuthorized
            }
            isSignedIn = true
            return try makeSession(email: email)
        }

        func signOut() async throws {
            isSignedIn = false
        }

        /// The session here ends only through `signOut`, so there is nothing to report.
        func authenticationStates() -> AsyncStream<AuthenticationState> {
            AsyncStream { _ in }
        }

        private func makeSession(email: String) throws -> AuthenticationSession {
            try AuthenticationSession(
                id: "ui-test-admin",
                email: email,
                displayName: "Test Administrator"
            )
        }
    }
#endif

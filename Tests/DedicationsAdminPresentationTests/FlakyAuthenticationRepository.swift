import DedicationsDomain

/// Fails to restore the session once, as without a connection, and then succeeds.
actor FlakyAuthenticationRepository: AuthenticationStateObserving {
    private let session: AuthenticationSession
    private var hasFailed = false

    init(session: AuthenticationSession) {
        self.session = session
    }

    func currentSession() async throws -> AuthenticationSession? {
        guard hasFailed else {
            hasFailed = true
            throw AuthenticationError.unavailable
        }
        return session
    }

    func signIn(email: String, password: String) async throws -> AuthenticationSession {
        session
    }

    func signOut() async throws {}

    func authenticationStates() -> AsyncStream<AuthenticationState> {
        AsyncStream { $0.finish() }
    }
}

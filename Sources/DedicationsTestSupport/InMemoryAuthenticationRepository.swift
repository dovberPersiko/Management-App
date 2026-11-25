import DedicationsDomain

/// Actor-backed authentication repository with configurable test credentials.
public actor InMemoryAuthenticationRepository: AuthenticationRepository {
    private let expectedEmail: String?
    private let expectedPassword: String?
    private let signInSession: AuthenticationSession?
    private let currentSessionError: AuthenticationError?
    private let signInError: AuthenticationError?
    private let signOutError: AuthenticationError?
    private var session: AuthenticationSession?

    /// Creates an authentication repository with optional accepted credentials.
    public init(
        expectedEmail: String? = nil,
        expectedPassword: String? = nil,
        signInSession: AuthenticationSession? = nil,
        currentSession: AuthenticationSession? = nil,
        currentSessionError: AuthenticationError? = nil,
        signInError: AuthenticationError? = nil,
        signOutError: AuthenticationError? = nil
    ) {
        self.expectedEmail = expectedEmail
        self.expectedPassword = expectedPassword
        self.signInSession = signInSession
        self.session = currentSession
        self.currentSessionError = currentSessionError
        self.signInError = signInError
        self.signOutError = signOutError
    }

    /// Returns the current in-memory session.
    public func currentSession() async throws -> AuthenticationSession? {
        if let currentSessionError {
            throw currentSessionError
        }
        return session
    }

    /// Authenticates only when the configured credentials match exactly.
    public func signIn(email: String, password: String) async throws -> AuthenticationSession {
        if let signInError {
            throw signInError
        }
        guard
            email == expectedEmail,
            password == expectedPassword,
            let signInSession
        else {
            throw AuthenticationError.invalidCredentials
        }
        session = signInSession
        return signInSession
    }

    /// Clears the current in-memory session.
    public func signOut() async throws {
        if let signOutError {
            throw signOutError
        }
        session = nil
    }
}

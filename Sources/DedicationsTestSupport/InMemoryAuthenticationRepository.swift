import DedicationsDomain
import Foundation

/// Actor-backed authentication repository with configurable test credentials.
public actor InMemoryAuthenticationRepository: AuthenticationStateObserving {
    private let expectedEmail: String?
    private let expectedPassword: String?
    private let signInSession: AuthenticationSession?
    private let currentSessionError: AuthenticationError?
    private let signInError: AuthenticationError?
    private let signOutError: AuthenticationError?
    private var session: AuthenticationSession?
    private var signedOutReason: AuthenticationError?
    private var observers = ObserverRegistry<Bool, AuthenticationState>()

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
        signedOutReason = nil
        observers.send(.signedIn(signInSession), to: true)
        return signInSession
    }

    /// Clears the current in-memory session.
    public func signOut() async throws {
        if let signOutError {
            throw signOutError
        }
        session = nil
        signedOutReason = nil
        observers.send(.signedOut(reason: nil), to: true)
    }

    /// Ends the session the way a removed administrator grant does.
    public func revokeAccess() {
        session = nil
        signedOutReason = .notAuthorized
        observers.send(.signedOut(reason: .notAuthorized), to: true)
    }

    /// Emits the state now and after each change.
    public func authenticationStates() -> AsyncStream<AuthenticationState> {
        let (stream, continuation) = AsyncStream<AuthenticationState>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let token = UUID()
        observers.add(token, key: true) { continuation.yield($0) }
        continuation.onTermination = { _ in Task { await self.removeObserver(token) } }
        continuation.yield(session.map { .signedIn($0) } ?? .signedOut(reason: signedOutReason))
        return stream
    }

    private func removeObserver(_ token: UUID) {
        observers.remove(token)
    }
}

import DedicationsDomain
@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
import Foundation

/// Firebase-backed authentication with Firestore administrator authorization.
@MainActor
public final class FirebaseAuthenticationRepository: AuthenticationStateObserving {
    private let auth: Auth
    private let firestore: Firestore
    private var state = AuthenticationState.signedOut(reason: nil)
    private var observers: [UUID: AsyncStream<AuthenticationState>.Continuation] = [:]
    private var grantListener: (any ListenerRegistration)?
    private var userListener: (any NSObjectProtocol)?
    /// Advances whenever the watch stops, so that a late callback from an earlier watch is ignored.
    private var watchGeneration = 0

    /// Creates a repository after `FirebaseBootstrap.configure(environment:)` has run.
    public init() {
        auth = Auth.auth()
        firestore = Firestore.firestore()
    }

    /// Restores Firebase's persisted user and revalidates administrator access on the server.
    public func currentSession() async throws -> AuthenticationSession? {
        try Task.checkCancellation()
        try await waitForAuthStateDelivery()
        guard let user = auth.currentUser else {
            endSession(reason: nil)
            return nil
        }

        do {
            let session = try await authorizedSession(for: user)
            beginSession(session)
            return session
        } catch let error as AuthenticationError {
            if error == .notAuthorized || error == .sessionExpired || error == .accountDisabled {
                endSession(reason: error)
                try? auth.signOut()
            }
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw map(error)
        }
    }

    /// Signs in with email/password, then requires an active administrator document.
    public func signIn(email: String, password: String) async throws -> AuthenticationSession {
        try Task.checkCancellation()
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedEmail.isEmpty, !password.isEmpty else {
            throw AuthenticationError.invalidCredentials
        }

        // End any open session first, so that a failed attempt leaves nobody signed in. The watch
        // stops before that, so that changing users does not look like the session expiring.
        stopWatching()
        try? auth.signOut()
        var didSignIn = false
        defer {
            if !didSignIn {
                publish(.signedOut(reason: nil))
            }
        }

        let user: User
        do {
            user = try await auth.signIn(withEmail: normalizedEmail, password: password).user
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw map(error)
        }

        do {
            let session = try await authorizedSession(for: user)
            didSignIn = true
            beginSession(session)
            return session
        } catch let error as AuthenticationError {
            try? auth.signOut()
            throw error
        } catch is CancellationError {
            try? auth.signOut()
            throw CancellationError()
        } catch {
            try? auth.signOut()
            throw map(error)
        }
    }

    /// Ends the persisted Firebase session.
    public func signOut() async throws {
        try Task.checkCancellation()
        stopWatching()
        do {
            try auth.signOut()
        } catch {
            if case let .signedIn(session) = state {
                watch(session.id)
            }
            throw map(error)
        }
        publish(.signedOut(reason: nil))
    }

    /// Emits the state now and after each change. An open session ends by itself when the
    /// administrator grant is removed or Firebase drops the user, for example after the account
    /// is disabled and its token expires.
    public func authenticationStates() -> AsyncStream<AuthenticationState> {
        let (stream, continuation) = AsyncStream<AuthenticationState>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let token = UUID()
        observers[token] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in self?.observers[token] = nil }
        }
        continuation.yield(state)
        return stream
    }

    private func publish(_ newState: AuthenticationState) {
        guard newState != state else {
            return
        }
        state = newState
        for observer in observers.values {
            observer.yield(newState)
        }
    }

    private func beginSession(_ session: AuthenticationSession) {
        publish(.signedIn(session))
        watch(session.id)
    }

    private func endSession(reason: AuthenticationError?) {
        stopWatching()
        guard case .signedIn = state else {
            return
        }
        publish(.signedOut(reason: reason))
    }

    /// Follows the administrator's grant and the signed-in user for as long as the session lasts.
    private func watch(_ userID: String) {
        stopWatching()
        let generation = watchGeneration
        grantListener =
            firestore
            .collection("admins")
            .document(userID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let reason = Self.revocationReason(snapshot: snapshot, error: error) else {
                    return
                }
                Task { @MainActor in self?.revoke(reason: reason, generation: generation) }
            }
        userListener = auth.addStateDidChangeListener { [weak self] _, user in
            guard user?.uid != userID else {
                return
            }
            Task { @MainActor in self?.revoke(reason: .sessionExpired, generation: generation) }
        }
    }

    private func stopWatching() {
        watchGeneration += 1
        grantListener?.remove()
        grantListener = nil
        if let userListener {
            auth.removeStateDidChangeListener(userListener)
        }
        userListener = nil
    }

    private func revoke(reason: AuthenticationError, generation: Int) {
        guard generation == watchGeneration else {
            return
        }
        endSession(reason: reason)
        try? auth.signOut()
    }

    /// Why a change to the grant ends the session, or `nil` when it does not.
    nonisolated private static func revocationReason(
        snapshot: DocumentSnapshot?,
        error: (any Error)?
    ) -> AuthenticationError? {
        if let error {
            // The rules stop allowing this read as soon as the grant is removed. Other failures,
            // such as being offline, say nothing about the grant.
            return switch FirestoreErrorCode.Code(rawValue: (error as NSError).code) {
            case .permissionDenied: .notAuthorized
            case .unauthenticated: .sessionExpired
            default: nil
            }
        }
        // A cached copy can be older than the server's.
        guard let snapshot, !snapshot.metadata.isFromCache else {
            return nil
        }
        return isAdministratorGrant(snapshot.data()) ? nil : .notAuthorized
    }

    nonisolated private static func isAdministratorGrant(_ data: [String: Any]?) -> Bool {
        data?["role"] as? String == "administrator" && data?["isActive"] as? Bool == true
    }

    /// Waits until Auth has delivered the state changes it has already queued. The first call
    /// after launch also waits for the persisted user to be restored.
    private func waitForAuthStateDelivery() async throws {
        await withCheckedContinuation { continuation in
            var handle: NSObjectProtocol?
            // Auth can call a new listener twice when the user changes before its first call.
            var isResumed = false
            handle = auth.addStateDidChangeListener { [weak auth] _, _ in
                if let handle {
                    auth?.removeStateDidChangeListener(handle)
                }
                if !isResumed {
                    isResumed = true
                    continuation.resume()
                }
            }
        }
        try Task.checkCancellation()
    }

    private func authorizedSession(for user: User) async throws -> AuthenticationSession {
        do {
            try await user.reload()
            try Task.checkCancellation()
            _ = try await user.getIDToken(forcingRefresh: true)
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw map(error)
        }

        let snapshot: DocumentSnapshot
        do {
            snapshot =
                try await firestore
                .collection("admins")
                .document(user.uid)
                .getDocument(source: .server)
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw mapAuthorizationRead(error)
        }

        guard Self.isAdministratorGrant(snapshot.data()) else {
            throw AuthenticationError.notAuthorized
        }

        // Firestore restarts its streams when it hears about a sign-in or a token refresh, and
        // then sends unacknowledged writes again. The rules refuse a repeated create, so a write
        // made before that notification arrives can fail although the server applied it.
        try await waitForAuthStateDelivery()

        guard let email = user.email, !email.isEmpty else {
            throw AuthenticationError.operationFailed(
                reason: "The administrator account has no email address.")
        }

        do {
            return try AuthenticationSession(
                id: user.uid,
                email: email,
                displayName: Self.normalizedDisplayName(user.displayName)
            )
        } catch {
            throw AuthenticationError.operationFailed(
                reason: "The authenticated user profile is invalid.")
        }
    }

    nonisolated static func normalizedDisplayName(_ displayName: String?) -> String? {
        guard let displayName,
            !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return nil
        }
        return displayName
    }

    private func mapAuthorizationRead(_ error: Error) -> AuthenticationError {
        let code = FirestoreErrorCode.Code(rawValue: (error as NSError).code)
        switch code {
        case .permissionDenied:
            return .notAuthorized
        case .unauthenticated:
            return .sessionExpired
        case .unavailable, .deadlineExceeded, .resourceExhausted:
            return .unavailable
        default:
            return .operationFailed(reason: "Administrator authorization could not be verified.")
        }
    }

    private func map(_ error: Error) -> AuthenticationError {
        if let error = error as? AuthenticationError {
            return error
        }
        let code = AuthErrorCode(rawValue: (error as NSError).code)
        switch code {
        case .invalidCredential, .invalidEmail, .userNotFound, .wrongPassword:
            return .invalidCredentials
        case .userDisabled:
            return .accountDisabled
        case .invalidUserToken, .userTokenExpired:
            return .sessionExpired
        case .networkError, .tooManyRequests:
            return .unavailable
        default:
            return .operationFailed(reason: "Authentication failed.")
        }
    }
}

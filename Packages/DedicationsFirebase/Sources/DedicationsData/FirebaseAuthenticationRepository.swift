import DedicationsDomain
@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
import Foundation

/// Firebase-backed authentication with Firestore administrator authorization.
@MainActor
public final class FirebaseAuthenticationRepository: AuthenticationRepository {
    private let auth: Auth
    private let firestore: Firestore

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
            return nil
        }

        do {
            return try await authorizedSession(for: user)
        } catch let error as AuthenticationError {
            if error == .notAuthorized || error == .sessionExpired || error == .accountDisabled {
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
            return try await authorizedSession(for: user)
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
        do {
            try auth.signOut()
        } catch {
            throw map(error)
        }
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

        guard
            let data = snapshot.data(),
            data["role"] as? String == "administrator",
            data["isActive"] as? Bool == true
        else {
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

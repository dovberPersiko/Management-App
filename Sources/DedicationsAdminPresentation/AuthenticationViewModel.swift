import DedicationsDomain
import Foundation
import Observation

/// Drives session restoration, administrator login, and logout.
@MainActor
@Observable
public final class AuthenticationViewModel {
    /// Email entered by the administrator.
    public var email = ""
    /// Password entered for the current login attempt; cleared after submission.
    public var password = ""
    /// Current authorized administrator session.
    public private(set) var session: AuthenticationSession?
    /// Whether persisted Firebase state is being restored.
    public private(set) var isRestoring = true
    /// Whether a login or logout request is running.
    public private(set) var isSubmitting = false
    /// User-facing description of the most recent authentication failure.
    public private(set) var errorMessage: String?

    private let repository: any AuthenticationRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a view model with an injected authentication repository.
    public init(repository: any AuthenticationRepository) {
        self.repository = repository
        errorMessageProvider = Self.defaultMessage(for:)
    }

    /// Creates a view model with injected authentication and localized error presentation.
    public init(
        repository: any AuthenticationRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.repository = repository
        self.errorMessageProvider = errorMessageProvider
    }

    /// Restores and revalidates a previously persisted Firebase session.
    public func restoreSession() async {
        isRestoring = true
        errorMessage = nil
        defer { isRestoring = false }

        do {
            session = try await repository.currentSession()
        } catch {
            session = nil
            errorMessage = errorMessageProvider(error)
        }
    }

    /// Authenticates with the entered email and password.
    public func signIn() async {
        guard !isSubmitting else {
            return
        }

        let submittedPassword = password
        isSubmitting = true
        errorMessage = nil
        defer {
            password = ""
            isSubmitting = false
        }

        do {
            session = try await repository.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: submittedPassword
            )
        } catch {
            session = nil
            errorMessage = errorMessageProvider(error)
        }
    }

    /// Signs out and removes the local authenticated session.
    public func signOut() async {
        guard !isSubmitting else {
            return
        }

        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            try await repository.signOut()
            session = nil
            email = ""
            password = ""
        } catch {
            errorMessage = errorMessageProvider(error)
        }
    }

    private static func defaultMessage(for error: Error) -> String {
        switch error as? AuthenticationError {
        case .invalidCredentials:
            return "The email or password is incorrect."
        case .accountDisabled:
            return "This account is disabled. Contact a Firebase project owner."
        case .notAuthorized:
            return "This account is not authorized to administer dedications."
        case .unauthenticated, .sessionExpired:
            return "Your session expired. Sign in again."
        case .unavailable:
            return "Authentication is temporarily unavailable. Try again."
        case let .operationFailed(reason):
            return reason
        case nil:
            return "Authentication failed."
        }
    }
}

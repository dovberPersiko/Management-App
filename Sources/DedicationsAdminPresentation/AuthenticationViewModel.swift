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
    /// Whether a persisted session could not be revalidated because the server is unreachable.
    /// The administrator stays signed in on the device and can retry.
    public private(set) var isRestoreOffline = false
    /// Whether a login or logout request is running.
    public private(set) var isSubmitting = false
    /// User-facing description of the most recent authentication failure.
    public private(set) var errorMessage: String?

    /// Whether the current input can be submitted.
    public var canSignIn: Bool {
        !isSubmitting
            && !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    private let repository: any AuthenticationStateObserving
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a view model with an injected authentication repository.
    public init(repository: any AuthenticationStateObserving) {
        self.repository = repository
        errorMessageProvider = Self.defaultMessage(for:)
    }

    /// Creates a view model with injected authentication and localized error presentation.
    public init(
        repository: any AuthenticationStateObserving,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.repository = repository
        self.errorMessageProvider = errorMessageProvider
    }

    /// Restores and revalidates a previously persisted Firebase session.
    public func restoreSession() async {
        isRestoring = true
        errorMessage = nil
        isRestoreOffline = false
        defer { isRestoring = false }

        do {
            session = try await repository.currentSession()
        } catch is CancellationError {
            return
        } catch AuthenticationError.unavailable {
            session = nil
            isRestoreOffline = true
        } catch {
            session = nil
            errorMessage = errorMessageProvider(error)
        }
    }

    /// Follows sign-in changes until the surrounding task is cancelled, so that the app returns
    /// to the sign-in screen when the session ends without a sign-out.
    public func observeAuthenticationState() async {
        for await state in await repository.authenticationStates() {
            switch state {
            case let .signedIn(newSession):
                session = newSession
            case let .signedOut(reason):
                session = nil
                if let reason {
                    errorMessage = errorMessageProvider(reason)
                }
            }
        }
    }

    /// Authenticates with the entered email and password.
    public func signIn() async {
        guard !isSubmitting else {
            return
        }

        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedEmail.isEmpty else {
            errorMessage = errorMessageProvider(AuthenticationInputError.emailRequired)
            return
        }
        guard Self.isValidEmail(normalizedEmail) else {
            errorMessage = errorMessageProvider(AuthenticationInputError.invalidEmail)
            return
        }
        guard !password.isEmpty else {
            errorMessage = errorMessageProvider(AuthenticationInputError.passwordRequired)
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
                email: normalizedEmail,
                password: submittedPassword
            )
        } catch is CancellationError {
            return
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
        } catch is CancellationError {
            return
        } catch {
            errorMessage = errorMessageProvider(error)
        }
    }

    private static func defaultMessage(for error: Error) -> String {
        if let inputError = error as? AuthenticationInputError {
            switch inputError {
            case .emailRequired:
                return "Enter your email address."
            case .invalidEmail:
                return "Enter a valid email address."
            case .passwordRequired:
                return "Enter your password."
            }
        }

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

    private static func isValidEmail(_ email: String) -> Bool {
        guard !email.contains(where: \Character.isWhitespace) else {
            return false
        }

        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else {
            return false
        }

        let domainParts = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domainParts.count >= 2 && domainParts.allSatisfy { !$0.isEmpty }
    }
}

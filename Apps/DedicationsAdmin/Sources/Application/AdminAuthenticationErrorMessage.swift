import DedicationsAdminPresentation
import DedicationsDomain
import Foundation

enum AdminAuthenticationErrorMessage {
    static func message(for error: Error) -> String {
        if let inputError = error as? AuthenticationInputError {
            switch inputError {
            case .emailRequired:
                return String(localized: "auth.error.emailRequired")
            case .invalidEmail:
                return String(localized: "auth.error.invalidEmail")
            case .passwordRequired:
                return String(localized: "auth.error.passwordRequired")
            }
        }

        return switch error as? AuthenticationError {
        case .invalidCredentials:
            String(localized: "auth.error.invalidCredentials")
        case .accountDisabled:
            String(localized: "auth.error.accountDisabled")
        case .notAuthorized:
            String(localized: "auth.error.notAuthorized")
        case .unauthenticated, .sessionExpired:
            String(localized: "auth.error.sessionExpired")
        case .unavailable:
            String(localized: "auth.error.unavailable")
        case let .operationFailed(reason):
            reason
        case nil:
            String(localized: "auth.error.generic")
        }
    }
}

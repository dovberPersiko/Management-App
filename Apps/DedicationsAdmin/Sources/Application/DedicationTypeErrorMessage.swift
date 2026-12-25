import DedicationsAdminPresentation
import DedicationsDomain
import Foundation

enum DedicationTypeErrorMessage {
    static func message(for error: Error) -> String {
        if let actionError = error as? DedicationTypeActionError {
            return switch actionError {
            case .titleRequired:
                String(localized: "types.error.titleRequired")
            case .invalidLanguage:
                String(localized: "application.error.invalidLanguage")
            case .duplicateLanguage:
                String(localized: "types.error.duplicateLanguage")
            case .tooManyLanguages:
                String(localized: "types.error.tooManyLanguages")
            case .inUse:
                String(localized: "types.error.inUse")
            }
        }

        if error is DomainValidationError {
            return String(localized: "types.error.invalidFields")
        }

        return switch error as? RepositoryError {
        case .unauthorized:
            String(localized: "repository.error.unauthorized")
        case .forbidden:
            String(localized: "repository.error.forbidden")
        case .unavailable:
            String(localized: "repository.error.unavailable")
        case .conflict:
            String(localized: "types.error.changedElsewhere")
        case .notFound:
            String(localized: "types.error.notFound")
        case .invalidData:
            String(localized: "repository.error.invalidData")
        case .operationFailed, nil:
            String(localized: "repository.error.generic")
        }
    }
}

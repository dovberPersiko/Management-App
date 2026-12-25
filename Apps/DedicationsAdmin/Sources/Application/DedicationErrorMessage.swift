import DedicationsDomain
import Foundation

enum DedicationErrorMessage {
    static func message(for error: Error) -> String {
        if let domainError = error as? DomainValidationError {
            return switch domainError {
            case .translationsEmpty:
                String(localized: "dedications.error.noSharedLanguage")
            case .dedicationDeleted, .dedicationNotDeleted:
                String(localized: "dedications.error.changedElsewhere")
            default:
                String(localized: "repository.error.invalidData")
            }
        }

        return switch error as? RepositoryError {
        case .unauthorized:
            String(localized: "repository.error.unauthorized")
        case .forbidden:
            String(localized: "repository.error.forbidden")
        case .unavailable:
            String(localized: "repository.error.unavailable")
        case .conflict:
            String(localized: "dedications.error.changedElsewhere")
        case .notFound:
            String(localized: "dedications.error.notFound")
        case .invalidData:
            String(localized: "repository.error.invalidData")
        case .operationFailed, nil:
            String(localized: "repository.error.generic")
        }
    }
}

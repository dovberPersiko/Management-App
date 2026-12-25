import DedicationsAdminPresentation
import DedicationsDomain
import Foundation

enum DedicationErrorMessage {
    static func message(for error: Error) -> String {
        if let editorError = error as? DedicationEditorError {
            return message(for: editorError)
        }

        if let domainError = error as? DomainValidationError {
            return switch domainError {
            case .translationsEmpty:
                String(localized: "dedications.error.noSharedLanguage")
            case .dedicationDeleted, .dedicationNotDeleted:
                String(localized: "dedications.error.changedElsewhere")
            default:
                String(localized: "dedication.error.invalidFields")
            }
        }

        return switch error as? RepositoryError {
        case .unauthorized:
            String(localized: "repository.error.unauthorized")
        case .forbidden:
            String(localized: "repository.error.forbidden")
        case .unavailable:
            String(localized: "repository.error.unavailable")
        case .conflict(.dedicationType, _):
            String(localized: "dedication.error.typeArchived")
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

    private static func message(for error: DedicationEditorError) -> String {
        switch error {
        case .typeRequired:
            String(localized: "dedication.error.typeRequired")
        case .textRequired:
            String(localized: "dedication.error.textRequired")
        case let .incompleteTranslation(language):
            String(localized: "dedication.error.incomplete \(name(of: language))")
        case .placementRequired:
            String(localized: "dedication.error.placementRequired")
        case .invalidDates:
            String(localized: "dedication.error.invalidDates")
        case let .defaultLanguageRequired(language):
            String(localized: "dedication.error.defaultRequired \(name(of: language))")
        }
    }

    private static func name(of language: LanguageIdentifier) -> String {
        Locale.current.localizedString(forIdentifier: language.value) ?? language.value
    }
}

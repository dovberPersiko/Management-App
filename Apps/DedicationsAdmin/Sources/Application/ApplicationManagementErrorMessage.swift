import DedicationsAdminPresentation
import DedicationsDomain
import Foundation

enum ApplicationManagementErrorMessage {
    static func message(for error: Error) -> String {
        if let inputError = error as? ApplicationEditorInputError {
            switch inputError {
            case .applicationIDRequired:
                return String(localized: "application.error.idRequired")
            case .nameRequired:
                return String(localized: "application.error.nameRequired")
            case .bundleIdentifierRequired:
                return String(localized: "application.error.bundleRequired")
            case .languageRequired:
                return String(localized: "application.error.languageRequired")
            case .invalidLanguage:
                return String(localized: "application.error.invalidLanguage")
            case .duplicateLanguage:
                return String(localized: "application.error.duplicateLanguage")
            case .tooManyLanguages:
                return String(localized: "application.error.tooManyLanguages")
            case .defaultLanguageRequired:
                return String(localized: "application.error.defaultLanguageRequired")
            }
        }

        if let actionError = error as? ApplicationActionError {
            switch actionError {
            case .hasDedications:
                return String(localized: "application.error.hasDedications")
            case .defaultLanguageLocked:
                return String(localized: "application.error.defaultLanguageLocked")
            case let .languageInUse(language):
                return String(localized: "application.error.languageInUse \(language)")
            }
        }

        if let validationError = error as? DomainValidationError {
            switch validationError {
            case .invalidIdentifier:
                return String(localized: "application.error.invalidID")
            case .invalidBundleIdentifier:
                return String(localized: "application.error.invalidBundle")
            case .defaultLanguageNotSupported:
                return String(localized: "application.error.defaultLanguageUnsupported")
            case .invalidLanguageIdentifier:
                return String(localized: "application.error.invalidLanguage")
            case .duplicateLanguage:
                return String(localized: "application.error.duplicateLanguage")
            case .supportedLanguagesEmpty:
                return String(localized: "application.error.languageRequired")
            case .tooManyLanguages:
                return String(localized: "application.error.tooManyLanguages")
            case .emptyValue, .valueTooLong, .invalidAuditDates, .invalidSchedule,
                .placementsEmpty, .negativeSortOrder, .negativeCount, .translationsEmpty,
                .localizedTitlesEmpty, .missingTranslations, .applicationMismatch,
                .forbiddenStatusTransition, .publishedVersionMissing, .dedicationDeleted,
                .dedicationNotDeleted, .invalidFeaturedLimit:
                return String(localized: "application.error.invalidFields")
            }
        }

        switch error as? RepositoryError {
        case .conflict(.bundleIdentifier, _):
            return String(localized: "application.error.duplicateBundle")
        case .conflict:
            return String(localized: "application.error.duplicateID")
        case .unauthorized:
            return String(localized: "repository.error.unauthorized")
        case .forbidden:
            return String(localized: "repository.error.forbidden")
        case .unavailable:
            return String(localized: "repository.error.unavailable")
        case .invalidData:
            return String(localized: "repository.error.invalidData")
        case .operationFailed:
            return String(localized: "repository.error.generic")
        case .notFound:
            return String(localized: "application.error.notFound")
        case nil:
            return String(localized: "repository.error.generic")
        }
    }
}

import DedicationsDomain
import Foundation
import Observation

/// Drives application creation and editing without exposing persistence details to SwiftUI.
@MainActor
@Observable
public final class ApplicationEditorViewModel {
    /// The stable identifier entered during creation.
    public var applicationID: String
    /// The administrator-visible application name.
    public var name: String
    /// The reverse-DNS bundle identifier.
    public var bundleIdentifier: String
    /// A pending language tag to add to the supported set.
    public var languageInput = ""
    /// Normalized supported language tags.
    public private(set) var supportedLanguages: [String]
    /// The normalized default language tag.
    public var defaultLanguage: String
    /// Whether the application is available to consumers.
    public var isActive: Bool
    /// Whether a persistence operation is in progress.
    public private(set) var isSaving = false
    /// A user-facing validation or persistence error.
    public private(set) var errorMessage: String?

    /// Whether this editor is updating an existing application.
    public var isEditing: Bool {
        originalApplication != nil
    }

    /// Whether the application has dedications, whose texts fall back to the default language.
    public let isDefaultLanguageLocked: Bool

    private let originalApplication: Application?
    private let repository: any ApplicationsRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates an editor with default user-facing error messages.
    public convenience init(
        application: Application?,
        isDefaultLanguageLocked: Bool = false,
        repository: any ApplicationsRepository
    ) {
        self.init(
            application: application,
            isDefaultLanguageLocked: isDefaultLanguageLocked,
            repository: repository,
            errorMessageProvider: Self.defaultMessage(for:)
        )
    }

    /// Creates an editor with an injectable error-message mapper.
    public init(
        application: Application?,
        isDefaultLanguageLocked: Bool = false,
        repository: any ApplicationsRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        originalApplication = application
        self.isDefaultLanguageLocked = isDefaultLanguageLocked
        self.repository = repository
        self.errorMessageProvider = errorMessageProvider
        applicationID = application?.id.value ?? ""
        name = application?.name ?? ""
        bundleIdentifier = application?.bundleIdentifier ?? ""
        supportedLanguages = application?.supportedLanguages.map(\.value) ?? []
        defaultLanguage = application?.defaultLanguage.value ?? ""
        isActive = application?.isActive ?? true
    }

    /// Validates and adds one normalized BCP 47 language tag.
    @discardableResult
    public func addLanguage() -> Bool {
        let value = languageInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            errorMessage = errorMessageProvider(ApplicationEditorInputError.languageRequired)
            return false
        }
        guard let language = try? LanguageIdentifier(value) else {
            errorMessage = errorMessageProvider(ApplicationEditorInputError.invalidLanguage)
            return false
        }
        guard !supportedLanguages.contains(language.value) else {
            errorMessage = errorMessageProvider(ApplicationEditorInputError.duplicateLanguage)
            return false
        }
        guard supportedLanguages.count < Application.maximumSupportedLanguageCount else {
            errorMessage = errorMessageProvider(ApplicationEditorInputError.tooManyLanguages)
            return false
        }

        supportedLanguages.append(language.value)
        if defaultLanguage.isEmpty {
            defaultLanguage = language.value
        }
        languageInput = ""
        errorMessage = nil
        return true
    }

    /// Removes a language and keeps the default selection valid when possible.
    public func removeLanguage(_ language: String) {
        guard !isDefaultLanguageLocked || language != defaultLanguage else {
            errorMessage = errorMessageProvider(ApplicationActionError.defaultLanguageLocked)
            return
        }
        supportedLanguages.removeAll { $0 == language }
        if defaultLanguage == language {
            defaultLanguage = supportedLanguages.first ?? ""
        }
        errorMessage = nil
    }

    /// Validates and persists the application. Returns whether the save succeeded.
    @discardableResult
    public func save() async -> Bool {
        guard !isSaving else {
            return false
        }

        if !languageInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !addLanguage()
        {
            return false
        }

        do {
            let application = try makeApplication()
            isSaving = true
            errorMessage = nil
            defer { isSaving = false }

            if originalApplication == nil {
                try await repository.create(application)
            } else {
                try await repository.save(application)
            }
            return true
        } catch is CancellationError {
            return false
        } catch RepositoryError.conflict(.application, _) where isEditing {
            // The only such conflict for a stored application: someone added a dedication and
            // the default language was changed here.
            errorMessage = errorMessageProvider(ApplicationActionError.defaultLanguageLocked)
            return false
        } catch {
            errorMessage = errorMessageProvider(error)
            return false
        }
    }

    private func makeApplication() throws -> Application {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedBundleIdentifier = bundleIdentifier.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !normalizedName.isEmpty else {
            throw ApplicationEditorInputError.nameRequired
        }
        guard !normalizedBundleIdentifier.isEmpty else {
            throw ApplicationEditorInputError.bundleIdentifierRequired
        }
        guard !supportedLanguages.isEmpty else {
            throw ApplicationEditorInputError.languageRequired
        }
        guard !defaultLanguage.isEmpty else {
            throw ApplicationEditorInputError.defaultLanguageRequired
        }

        let id: ApplicationID
        let createdAt: Date
        if let originalApplication {
            id = originalApplication.id
            createdAt = originalApplication.createdAt
        } else {
            let normalizedID = applicationID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !normalizedID.isEmpty else {
                throw ApplicationEditorInputError.applicationIDRequired
            }
            id = try ApplicationID(normalizedID)
            createdAt = .now
        }

        let updatedAt = max(Date.now, originalApplication?.updatedAt ?? createdAt)
        return try Application(
            id: id,
            name: normalizedName,
            bundleIdentifier: normalizedBundleIdentifier,
            supportedLanguages: try supportedLanguages.map(LanguageIdentifier.init),
            defaultLanguage: try LanguageIdentifier(defaultLanguage),
            isActive: isActive,
            presentation: originalApplication?.presentation ?? .standard,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func defaultMessage(for error: Error) -> String {
        if let inputError = error as? ApplicationEditorInputError {
            switch inputError {
            case .applicationIDRequired:
                return "Enter a unique application ID."
            case .nameRequired:
                return "Enter an application name."
            case .bundleIdentifierRequired:
                return "Enter a bundle identifier."
            case .languageRequired:
                return "Add at least one supported language."
            case .invalidLanguage:
                return "Enter a valid language tag, such as en or he."
            case .duplicateLanguage:
                return "That language is already supported."
            case .tooManyLanguages:
                return "An application can support at most five languages."
            case .defaultLanguageRequired:
                return "Select a default language."
            }
        }

        if error as? ApplicationActionError == .defaultLanguageLocked {
            return "The default language cannot change while the application has dedications."
        }

        if let validationError = error as? DomainValidationError {
            switch validationError {
            case .invalidIdentifier:
                return "Use only letters, numbers, hyphens, underscores, or periods in the ID."
            case .invalidBundleIdentifier:
                return "Enter a valid reverse-DNS bundle identifier."
            case .defaultLanguageNotSupported:
                return "The default language must be one of the supported languages."
            case .invalidLanguageIdentifier:
                return "Enter a valid language tag, such as en or he."
            case .duplicateLanguage:
                return "Each supported language must be unique."
            case .supportedLanguagesEmpty:
                return "Add at least one supported language."
            case .tooManyLanguages:
                return "An application can support at most five languages."
            case .emptyValue, .valueTooLong, .invalidAuditDates, .invalidSchedule,
                .placementsEmpty, .negativeSortOrder, .negativeCount, .translationsEmpty,
                .localizedTitlesEmpty, .missingTranslations, .applicationMismatch,
                .forbiddenStatusTransition, .publishedVersionMissing, .dedicationDeleted,
                .dedicationNotDeleted, .invalidFeaturedLimit:
                return "Check the application fields and try again."
            }
        }

        switch error as? RepositoryError {
        case .conflict(.bundleIdentifier, _):
            return "Another application already uses this bundle identifier."
        case .conflict:
            return "An application with this ID already exists."
        case .unauthorized:
            return "Sign in again to save this application."
        case .forbidden:
            return "You do not have permission to save this application."
        case .unavailable:
            return "The service is temporarily unavailable. Try again."
        case let .invalidData(reason), let .operationFailed(reason):
            return reason
        case .notFound:
            return "This application no longer exists."
        case nil:
            return "The application could not be saved."
        }
    }
}

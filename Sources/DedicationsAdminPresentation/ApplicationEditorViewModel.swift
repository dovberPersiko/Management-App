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

    /// Whether the dedication type title is shown.
    public var showsTypeTitle: Bool
    /// Whether the optional description is shown.
    public var showsDescription: Bool
    /// Whether only some featured dedications are shown at once.
    public var limitsFeatured: Bool
    /// Most featured dedications shown at once, when `limitsFeatured` is on.
    public var featuredLimit: Int
    /// Languages in which a dedication of this application has text.
    public private(set) var languagesInUse: Set<String> = []

    /// Whether the application has dedications, whose texts fall back to the default language.
    public let isDefaultLanguageLocked: Bool

    private let originalApplication: Application?
    private let repository: any ApplicationsRepository
    private let records: (any DedicationRecordsRepository)?
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates an editor with default user-facing error messages.
    public convenience init(
        application: Application?,
        isDefaultLanguageLocked: Bool = false,
        repository: any ApplicationsRepository,
        records: (any DedicationRecordsRepository)? = nil
    ) {
        self.init(
            application: application,
            isDefaultLanguageLocked: isDefaultLanguageLocked,
            repository: repository,
            records: records,
            errorMessageProvider: Self.defaultMessage(for:)
        )
    }

    /// Creates an editor with an injectable error-message mapper.
    public init(
        application: Application?,
        isDefaultLanguageLocked: Bool = false,
        repository: any ApplicationsRepository,
        records: (any DedicationRecordsRepository)?,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        originalApplication = application
        self.isDefaultLanguageLocked = isDefaultLanguageLocked
        self.repository = repository
        self.records = records
        self.errorMessageProvider = errorMessageProvider
        applicationID = application?.id.value ?? ""
        name = application?.name ?? ""
        bundleIdentifier = application?.bundleIdentifier ?? ""
        supportedLanguages = application?.supportedLanguages.map(\.value) ?? []
        defaultLanguage = application?.defaultLanguage.value ?? ""
        isActive = application?.isActive ?? true
        let presentation = application?.presentation ?? .standard
        showsTypeTitle = presentation.showsTypeTitle
        showsDescription = presentation.showsDescription
        limitsFeatured = presentation.featuredLimit != nil
        featuredLimit = presentation.featuredLimit ?? Self.suggestedFeaturedLimit
    }

    /// The limit offered when limiting is first turned on.
    private static let suggestedFeaturedLimit = 3

    /// Reads which languages have text, so that removing one of them is refused at once.
    public func loadLanguagesInUse() async {
        do {
            languagesInUse = try await readLanguagesInUse()
        } catch is CancellationError {
            return
        } catch {
            errorMessage = errorMessageProvider(error)
        }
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
        guard !languagesInUse.contains(language) else {
            errorMessage = errorMessageProvider(ApplicationActionError.languageInUse(language))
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
                try await requireNoText(inLanguagesRemovedBy: application)
                try await repository.save(application)
            }
            return true
        } catch is CancellationError {
            return false
        } catch let error as ApplicationActionError {
            errorMessage = errorMessageProvider(error)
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

    /// Every language of every record's texts, removed records included, since they can be
    /// restored.
    private func readLanguagesInUse() async throws -> Set<String> {
        guard let records, let originalApplication else {
            return []
        }
        let stored = try await records.records(applicationId: originalApplication.id)
        return Set(
            stored.flatMap { record in
                [record.draft, record.published].compactMap(\.self)
                    .flatMap { $0.translations.keys.map(\.value) }
            }
        )
    }

    /// Reads again before saving, because a text may have been added since the editor opened.
    private func requireNoText(inLanguagesRemovedBy application: Application) async throws {
        guard let originalApplication else {
            return
        }
        let removed = Set(originalApplication.supportedLanguages)
            .subtracting(application.supportedLanguages)
            .map(\.value)
        guard !removed.isEmpty else {
            return
        }
        let inUse = try await readLanguagesInUse()
        if let language = removed.sorted().first(where: inUse.contains) {
            throw ApplicationActionError.languageInUse(language)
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
            presentation: try PresentationSettings(
                showsTypeTitle: showsTypeTitle,
                showsDescription: showsDescription,
                featuredLimit: limitsFeatured ? featuredLimit : nil
            ),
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

        if let actionError = error as? ApplicationActionError {
            switch actionError {
            case .hasDedications:
                return "This application has dedications, so it cannot be deleted."
            case .defaultLanguageLocked:
                return "The default language cannot change while the application has dedications."
            case let .languageInUse(language):
                return "Dedications, including removed ones, still have text in \(language)."
            }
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

import DedicationsDomain
import Foundation
import Observation

/// Creates or edits one dedication type.
@MainActor
@Observable
public final class DedicationTypeEditorViewModel {
    /// One field for each language.
    public var titles: [DedicationTypeTitle]
    /// A pending language tag to add a field for.
    public var languageInput = ""
    /// Whether the type can be chosen for new dedications.
    public var isActive: Bool
    /// Whether the type is being saved.
    public private(set) var isSaving = false
    /// A user-facing validation or persistence error.
    public private(set) var errorMessage: String?

    /// Whether this editor is updating an existing type.
    public var isEditing: Bool {
        original != nil
    }

    private let original: DedicationType?
    private let repository: any DedicationTypesRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates an editor. Hebrew and English fields are always offered.
    public init(
        type: DedicationType?,
        repository: any DedicationTypesRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        original = type
        self.repository = repository
        self.errorMessageProvider = errorMessageProvider
        var stored: [String: String] = [:]
        for (language, title) in type?.localizedTitles ?? [:] {
            stored[language.value] = title
        }
        let offered = ["he", "en"]
        let others = stored.keys.filter { !offered.contains($0) }.sorted()
        titles = (offered + others).map {
            DedicationTypeTitle(language: $0, text: stored[$0] ?? "")
        }
        isActive = type?.isActive ?? true
    }

    /// Adds a title field for the entered language.
    public func addLanguage() {
        let value = languageInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let language = try? LanguageIdentifier(value) else {
            errorMessage = errorMessageProvider(DedicationTypeActionError.invalidLanguage)
            return
        }
        guard !titles.contains(where: { $0.language == language.value }) else {
            errorMessage = errorMessageProvider(DedicationTypeActionError.duplicateLanguage)
            return
        }
        titles.append(DedicationTypeTitle(language: language.value, text: ""))
        languageInput = ""
        errorMessage = nil
    }

    /// Validates and saves the type. Returns whether it was saved.
    public func save() async -> Bool {
        guard !isSaving else {
            return false
        }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            var localized: [LanguageIdentifier: String] = [:]
            for title in titles {
                let text = title.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    localized[try LanguageIdentifier(title.language)] = text
                }
            }
            guard !localized.isEmpty else {
                throw DedicationTypeActionError.titleRequired
            }
            guard localized.count <= Application.maximumSupportedLanguageCount else {
                throw DedicationTypeActionError.tooManyLanguages
            }
            try await repository.save(try await makeType(titles: localized))
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorMessage = errorMessageProvider(error)
            return false
        }
    }

    private func makeType(titles: [LanguageIdentifier: String]) async throws -> DedicationType {
        let id: DedicationTypeID
        let sortOrder: Int
        if let original {
            id = original.id
            // Read again, since the list may have been reordered elsewhere.
            sortOrder = try await repository.dedicationType(id: id).sortOrder
        } else {
            id = try DedicationTypeID("type-\(UUID().uuidString.lowercased().prefix(8))")
            let existing = try await repository.dedicationTypes()
            sortOrder = DisplayOrder.positionAtEnd(of: existing.map(\.sortOrder))
        }
        return try DedicationType(
            id: id,
            localizedTitles: titles,
            sortOrder: sortOrder,
            isActive: isActive
        )
    }
}

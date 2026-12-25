import DedicationsDomain
import Foundation
import Observation

/// Creates, edits and publishes one dedication.
@MainActor
@Observable
public final class DedicationEditorViewModel {
    /// The fields being edited.
    public var form: DedicationForm
    /// The stored record, or `nil` until a new dedication is first saved.
    public private(set) var record: DedicationRecord?
    /// Every dedication type.
    public private(set) var types: [DedicationType] = []
    /// Whether an action is running.
    public private(set) var isWorking = false
    /// A user-facing validation or persistence error.
    public private(set) var errorMessage: String?
    /// Whether the record changed elsewhere, so that it must be read again before saving.
    public private(set) var isStale = false

    /// The application that owns the dedication.
    public let application: Application

    /// Whether the fields differ from what is stored.
    public var hasUnsavedChanges: Bool {
        form != baseline
    }

    /// The types that can be chosen: the active ones, and the one the record already has.
    public var selectableTypes: [DedicationType] {
        types.filter { $0.isActive || $0.id == record?.draft.typeId }
    }

    /// Languages of the application that have no complete text.
    public var missingLanguages: [LanguageIdentifier] {
        form.translations
            .filter { trimmed($0.name).isEmpty || title(for: $0).isEmpty }
            .map(\.language)
    }

    /// Whether publishing is blocked for want of text in the default language.
    public var lacksDefaultLanguage: Bool {
        missingLanguages.contains(application.defaultLanguage)
    }

    /// Whether publishing would change anything that the record allows.
    public var canPublish: Bool {
        guard !lacksDefaultLanguage, !isStale else {
            return false
        }
        guard let record else {
            return true
        }
        guard record.status.canTransition(to: .published) else {
            return false
        }
        return record.status != .published || hasUnsavedChanges || record.hasUnpublishedChanges
    }

    private var baseline: DedicationForm
    /// Fixed for the editor's lifetime, so that trying again cannot create a second record.
    private let newID: DedicationID?
    private let records: any DedicationRecordsRepository
    private let typesRepository: any DedicationTypesRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates an editor for a record, or for a new dedication when `record` is `nil`.
    public init(
        record: DedicationRecord?,
        application: Application,
        records: any DedicationRecordsRepository,
        types: any DedicationTypesRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.record = record
        self.application = application
        self.records = records
        typesRepository = types
        self.errorMessageProvider = errorMessageProvider
        newID = record?.id ?? (try? DedicationID("dedication-\(UUID().uuidString.lowercased())"))
        let form = DedicationForm(application: application, content: record?.draft)
        self.form = form
        baseline = form
    }

    /// Chooses a type. A title that repeats the previous type's own title is cleared, so that it
    /// follows the new type.
    public func chooseType(_ id: DedicationTypeID?) {
        let previous = types.first { $0.id == form.typeID }
        form.typeID = id
        for index in form.translations.indices {
            let language = form.translations[index].language
            if let inherited = previous?.localizedTitles[language],
                trimmed(form.translations[index].title) == inherited
            {
                form.translations[index].title = ""
            }
        }
    }

    /// What a reader of `language` would see if the fields were published as they are, or `nil`
    /// when the dedication would be hidden for want of text.
    public func preview(language requested: LanguageIdentifier) -> DedicationPreview? {
        let complete = form.translations.filter {
            !trimmed($0.name).isEmpty && !title(for: $0).isEmpty
        }
        guard
            let language = LanguageFallback.language(
                requested: requested,
                default: application.defaultLanguage,
                available: complete.map(\.language)
            ),
            let entry = complete.first(where: { $0.language == language })
        else {
            return nil
        }

        // The label is in the language of the text, so that one card does not mix languages.
        var typeTitle: String?
        if application.presentation.showsTypeTitle,
            let titles = types.first(where: { $0.id == form.typeID })?.localizedTitles,
            let shown = LanguageFallback.language(
                requested: language,
                default: application.defaultLanguage,
                available: titles.keys
            ),
            titles[shown] != title(for: entry)
        {
            typeTitle = titles[shown]
        }
        let details = trimmed(entry.details)

        return DedicationPreview(
            typeTitle: typeTitle,
            title: title(for: entry),
            name: trimmed(entry.name),
            details: application.presentation.showsDescription && !details.isEmpty
                ? details : nil,
            language: language
        )
    }

    /// Loads the types. A new dedication starts with the first active one.
    public func load() async {
        errorMessage = nil
        do {
            types = try await typesRepository.dedicationTypes()
            if record == nil, form.typeID == nil {
                let first = types.first(where: \.isActive)?.id
                form.typeID = first
                baseline.typeID = first
            }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = errorMessageProvider(error)
        }
    }

    /// Saves the fields as the draft. What is public does not change.
    public func saveDraft() async -> Bool {
        await perform {
            try await self.persist()
        }
    }

    /// Saves the fields and makes them public.
    public func publish() async -> Bool {
        await perform {
            guard !self.lacksDefaultLanguage else {
                throw DedicationEditorError.defaultLanguageRequired(
                    self.application.defaultLanguage)
            }
            try await self.persist()
            guard let record = self.record else {
                return
            }
            self.adopt(try await self.records.publish(record.reference))
        }
    }

    /// Withdraws the public version. Unsaved fields stay as they are.
    public func unpublish() async -> Bool {
        await changeState { try await $0.unpublish($1) }
    }

    /// Retires the dedication. Unsaved fields stay as they are.
    public func archive() async -> Bool {
        await changeState { try await $0.archive($1) }
    }

    /// Returns an archived dedication to draft. Unsaved fields stay as they are.
    public func unarchive() async -> Bool {
        await changeState { try await $0.unarchive($1) }
    }

    /// Moves the dedication to the trash.
    public func delete() async -> Bool {
        await changeState { try await $0.delete($1) }
    }

    /// Reads the stored record again, replacing the fields with it.
    public func reload() async {
        guard let id = record?.id ?? newID else {
            return
        }
        _ = await perform {
            let stored = try await self.records.record(
                id: id, applicationId: self.application.id)
            self.isStale = false
            self.adopt(stored)
        }
    }

    private func persist() async throws {
        if record != nil, !hasUnsavedChanges {
            return
        }
        let content = try content()
        if let record {
            adopt(try await records.updateDraft(content, of: record.reference))
        } else if let newID {
            adopt(try await records.create(content, id: newID, applicationId: application.id))
        }
    }

    private func changeState(
        _ change:
            @escaping (any DedicationRecordsRepository, DedicationRecordReference) async throws
            -> DedicationRecord
    ) async -> Bool {
        await perform {
            guard let record = self.record else {
                return
            }
            let changed = try await change(self.records, record.reference)
            let keepsEdits = self.hasUnsavedChanges
            let edited = self.form
            self.adopt(changed)
            if keepsEdits {
                self.form = edited
            }
        }
    }

    private func adopt(_ stored: DedicationRecord) {
        record = stored
        form = DedicationForm(application: application, content: stored.draft)
        baseline = form
    }

    private func perform(_ action: () async throws -> Void) async -> Bool {
        guard !isWorking else {
            return false
        }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try await action()
            return true
        } catch is CancellationError {
            return false
        } catch {
            switch error {
            case RepositoryError.conflict(.dedication, _):
                isStale = true
            case RepositoryError.conflict(.dedicationType, _):
                // The type was archived elsewhere. The list of choices is read again.
                types = (try? await typesRepository.dedicationTypes()) ?? types
            default:
                break
            }
            errorMessage = errorMessageProvider(error)
            return false
        }
    }

    private func content() throws -> DedicationContent {
        guard let typeID = form.typeID else {
            throw DedicationEditorError.typeRequired
        }
        var translations: [LanguageIdentifier: DedicationTranslation] = [:]
        for entry in form.translations where !entry.isEmpty {
            let name = trimmed(entry.name)
            let title = title(for: entry)
            guard !name.isEmpty, !title.isEmpty else {
                throw DedicationEditorError.incompleteTranslation(entry.language)
            }
            let details = trimmed(entry.details)
            translations[entry.language] = try DedicationTranslation(
                title: title,
                name: name,
                description: details.isEmpty ? nil : details
            )
        }
        guard !translations.isEmpty else {
            throw DedicationEditorError.textRequired
        }
        guard !form.placements.isEmpty else {
            throw DedicationEditorError.placementRequired
        }
        if let start = form.startDate, let end = form.endDate, start >= end {
            throw DedicationEditorError.invalidDates
        }
        return try DedicationContent(
            typeId: typeID,
            translations: translations,
            isFeatured: form.isFeatured,
            placements: form.placements,
            schedule: try PublicationSchedule(startDate: form.startDate, endDate: form.endDate)
        )
    }

    /// The entered title, or the type's own title in that language. Names are never filled in.
    private func title(for entry: DedicationTranslationForm) -> String {
        let entered = trimmed(entry.title)
        if !entered.isEmpty {
            return entered
        }
        return types.first { $0.id == form.typeID }?.localizedTitles[entry.language] ?? ""
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

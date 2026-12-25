import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Foundation
import Testing

@MainActor
struct DedicationEditorViewModelTests {
    @Test
    func aNewDraftIsSavedTrimmedWithTheTypesTitle() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()
        #expect(editor.form.typeID?.value == "memorial")
        #expect(!editor.hasUnsavedChanges)

        editor.form.translations[0].name = "  Sarah  "
        #expect(editor.hasUnsavedChanges)
        #expect(await editor.saveDraft())

        let stored = try #require(await world.stored().first)
        let english = try #require(stored.draft.translations[try LanguageIdentifier("en")])
        #expect(english.name == "Sarah")
        #expect(english.title == "In memory of")
        #expect(stored.draft.translations.count == 1)
        #expect(stored.status == .draft)
        #expect(!editor.hasUnsavedChanges)
    }

    @Test
    func incompleteFieldsAreExplainedAndNothingIsStored() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()

        #expect(await !editor.saveDraft())
        editor.form.translations[0].details = "Only a description"
        #expect(await !editor.saveDraft())
        editor.form.translations[0].name = "Sarah"
        editor.form.placements = []
        #expect(await !editor.saveDraft())
        editor.form.placements = [.splash]
        editor.form.startDate = Date(timeIntervalSince1970: 2_000)
        editor.form.endDate = Date(timeIntervalSince1970: 1_000)
        #expect(await !editor.saveDraft())

        #expect(editor.errorMessage != nil)
        #expect(await world.stored().isEmpty)
    }

    @Test
    func publishingNeedsTheDefaultLanguageAndWarnsAboutOthers() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()
        editor.form.translations[1].name = "שרה"

        #expect(editor.lacksDefaultLanguage)
        #expect(!editor.canPublish)
        #expect(await !editor.publish())
        #expect(await world.stored().isEmpty)

        editor.form.translations[1].name = ""
        editor.form.translations[0].name = "Sarah"
        #expect(editor.missingLanguages.map(\.value) == ["he"])
        #expect(editor.canPublish)
        #expect(await editor.publish())

        let stored = try #require(await world.stored().first)
        #expect(stored.status == .published)
        #expect(stored.publicContent == stored.draft)
    }

    @Test
    func savingADraftLeavesThePublishedVersion() async throws {
        let world = try World()
        let first = world.editor()
        await first.load()
        first.form.translations[0].name = "Sarah"
        #expect(await first.publish())

        let editor = world.editor(record: try #require(await world.stored().first))
        await editor.load()
        #expect(!editor.canPublish)
        editor.form.translations[0].name = "Rivka"
        #expect(editor.canPublish)
        #expect(await editor.saveDraft())

        let stored = try #require(await world.stored().first)
        #expect(stored.hasUnpublishedChanges)
        #expect(stored.publicContent?.translations.values.first?.name == "Sarah")
    }

    @Test
    func aChangeFromAnotherDeviceIsNotOverwritten() async throws {
        let world = try World()
        let first = world.editor()
        await first.load()
        first.form.translations[0].name = "Sarah"
        #expect(await first.saveDraft())
        let record = try #require(await world.stored().first)

        let mine = world.editor(record: record)
        let theirs = world.editor(record: record)
        await mine.load()
        await theirs.load()
        theirs.form.translations[0].name = "Theirs"
        #expect(await theirs.saveDraft())
        mine.form.translations[0].name = "Mine"

        #expect(await !mine.saveDraft())
        #expect(mine.isStale)
        #expect(mine.form.translations[0].name == "Mine")
        #expect(await world.stored().first?.draft.translations.values.first?.name == "Theirs")

        await mine.reload()
        #expect(!mine.isStale)
        #expect(mine.form.translations[0].name == "Theirs")
        #expect(!mine.hasUnsavedChanges)
    }

    @Test
    func stateChangesKeepUnsavedText() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()
        editor.form.translations[0].name = "Sarah"
        #expect(await editor.publish())
        editor.form.translations[0].name = "Not saved yet"

        #expect(await editor.unpublish())
        #expect(editor.record?.status == .unpublished)
        #expect(editor.form.translations[0].name == "Not saved yet")
        #expect(editor.hasUnsavedChanges)

        #expect(await editor.archive())
        #expect(!editor.canPublish)
        #expect(await editor.unarchive())
        #expect(editor.record?.status == .draft)
        #expect(await editor.delete())
        #expect(await world.stored().first?.deletedAt != nil)
    }

    @Test
    func anInactiveTypeIsOfferedOnlyToTheRecordThatHasIt() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()
        #expect(editor.selectableTypes.map(\.id.value) == ["memorial"])
        editor.form.translations[0].name = "Sarah"
        #expect(await editor.saveDraft())

        try await world.types.save(world.type("memorial", isActive: false))
        let existing = world.editor(record: try #require(await world.stored().first))
        await existing.load()
        #expect(existing.selectableTypes.map(\.id.value) == ["memorial"])
        let new = world.editor()
        await new.load()
        #expect(new.selectableTypes.isEmpty)
        #expect(new.form.typeID == nil)
    }

    @Test
    func anArchivedTypeDoesNotLockTheEditor() async throws {
        let world = try World()
        let repository = FlakyDedicationRecordsRepository(base: world.records)
        await repository.failCreation(with: .conflict(resource: .dedicationType, id: "memorial"))
        let editor = DedicationEditorViewModel(
            record: nil,
            application: world.application,
            records: repository,
            types: world.types,
            errorMessageProvider: { "\($0)" }
        )
        await editor.load()
        editor.form.translations[0].name = "Sarah"

        #expect(await !editor.saveDraft())

        #expect(!editor.isStale)
        #expect(editor.errorMessage != nil)
        #expect(editor.form.translations[0].name == "Sarah")
    }

    @Test
    func aTitleTakenFromTheTypeFollowsTheNextType() async throws {
        let world = try World()
        let defaults = try DedicationType.defaults()
        try await world.types.save(defaults[1])
        let editor = world.editor()
        await editor.load()
        editor.form.translations[0].title = "In memory of"
        editor.form.translations[1].title = "כותרת משלי"

        editor.chooseType(defaults[1].id)

        #expect(editor.form.translations[0].title.isEmpty)
        #expect(editor.form.translations[1].title == "כותרת משלי")
    }

    @Test
    func unsavedFieldsArePreviewedWithTheReadersFallback() async throws {
        let world = try World()
        let editor = world.editor()
        await editor.load()
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        #expect(editor.preview(language: english) == nil)

        editor.form.translations[0].name = "Sarah"
        editor.form.translations[0].details = "A note"

        let shown = try #require(editor.preview(language: hebrew))
        #expect(shown.language == english)
        #expect(shown.name == "Sarah")
        #expect(shown.title == "In memory of")
        // The heading came from the type, so the label would only repeat it.
        #expect(shown.typeTitle == nil)
        #expect(shown.details == "A note")
        #expect(await world.stored().isEmpty)

        editor.form.translations[0].title = "Remembering"
        #expect(editor.preview(language: hebrew)?.typeTitle == "In memory of")
        editor.form.translations[0].title = ""

        editor.form.translations[0].name = ""
        editor.form.translations[1].name = "שרה"
        #expect(editor.preview(language: english) == nil)
        #expect(editor.preview(language: hebrew)?.language == hebrew)
    }

    /// One application, one active type and no records.
    private struct World {
        let application: Application
        let types: InMemoryDedicationTypesRepository
        let records: InMemoryDedicationRecordsRepository

        init() throws {
            let english = try LanguageIdentifier("en")
            let date = Date(timeIntervalSince1970: 1_700_000_000)
            application = try Application(
                id: ApplicationID("app"),
                name: "App",
                bundleIdentifier: "com.example.app",
                supportedLanguages: [english, try LanguageIdentifier("he")],
                defaultLanguage: english,
                isActive: true,
                createdAt: date,
                updatedAt: date
            )
            types = try InMemoryDedicationTypesRepository(
                dedicationTypes: [try DedicationType.defaults()[0]])
            records = try InMemoryDedicationRecordsRepository(
                applications: InMemoryApplicationsRepository(applications: [application]))
        }

        @MainActor
        func editor(record: DedicationRecord? = nil) -> DedicationEditorViewModel {
            DedicationEditorViewModel(
                record: record,
                application: application,
                records: records,
                types: types,
                errorMessageProvider: { "\($0)" }
            )
        }

        func stored() async -> [DedicationRecord] {
            await records.records(applicationId: application.id)
        }

        func type(_ id: String, isActive: Bool) throws -> DedicationType {
            let stored = try DedicationType.defaults()[0]
            return try DedicationType(
                id: DedicationTypeID(id),
                localizedTitles: stored.localizedTitles,
                sortOrder: stored.sortOrder,
                isActive: isActive
            )
        }
    }
}

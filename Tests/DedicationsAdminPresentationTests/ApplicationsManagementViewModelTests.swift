import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Foundation
import Testing

@MainActor
struct ApplicationsManagementViewModelTests {
    @Test
    func listLoadsPrecomputedDedicationCounts() async throws {
        let application = try makeApplication()
        let summary = try ApplicationSummary(
            application: application,
            dedicationCount: 7
        )
        let repository = try InMemoryApplicationsRepository(summaries: [summary])
        let viewModel = ApplicationsListViewModel(repository: repository)

        await viewModel.load()

        #expect(viewModel.state == .content([summary]))
    }

    @Test
    func searchMatchesNameBundleIdentifierAndApplicationID() async throws {
        let first = try ApplicationSummary(
            application: makeApplication(),
            dedicationCount: 1
        )
        let second = try ApplicationSummary(
            application: makeApplication(
                id: "prayer-app",
                name: "Community Prayers",
                bundleIdentifier: "org.example.prayers"
            ),
            dedicationCount: 2
        )
        let viewModel = ApplicationsListViewModel(
            repository: try InMemoryApplicationsRepository(summaries: [first, second]),
            initialState: .content([first, second])
        )

        viewModel.searchText = "prayer"
        #expect(viewModel.visibleSummaries == [second])

        viewModel.searchText = "com.example"
        #expect(viewModel.visibleSummaries == [first])

        viewModel.searchText = "sample-app"
        #expect(viewModel.visibleSummaries == [first])
    }

    @Test
    func togglingActiveStatusPreservesCountsAndIdentity() async throws {
        let application = try makeApplication()
        let summary = try ApplicationSummary(
            application: application,
            dedicationCount: 5
        )
        let repository = try InMemoryApplicationsRepository(summaries: [summary])
        let viewModel = ApplicationsListViewModel(
            repository: repository,
            initialState: .content([summary])
        )

        await viewModel.toggleActive(id: application.id)

        let updated = try #require(viewModel.visibleSummaries.first)
        #expect(updated.id == application.id)
        #expect(!updated.application.isActive)
        #expect(updated.dedicationCount == 5)
        #expect(try await repository.application(id: application.id) == updated.application)
    }

    @Test
    func deletingRemovesTheApplicationFromTheList() async throws {
        let application = try makeApplication()
        let summary = try ApplicationSummary(application: application, dedicationCount: 0)
        let repository = try InMemoryApplicationsRepository(summaries: [summary])
        let viewModel = ApplicationsListViewModel(repository: repository)
        await viewModel.load()

        let isDeleted = await viewModel.delete(id: application.id)

        #expect(isDeleted)
        #expect(viewModel.state == .empty)
        #expect(try await repository.applications().isEmpty)
    }

    @Test
    func deletingAnApplicationThatGainedADedicationIsExplained() async throws {
        let summary = try ApplicationSummary(application: makeApplication(), dedicationCount: 0)
        let viewModel = ApplicationsListViewModel(
            repository: RefusingApplicationsRepository(summary: summary))
        await viewModel.load()

        let isDeleted = await viewModel.delete(id: summary.id)

        #expect(!isDeleted)
        #expect(viewModel.state == .content([summary]))
        #expect(
            viewModel.actionErrorMessage
                == "This application has dedications, so it cannot be deleted.")
    }

    @Test
    func reloadingWithoutAConnectionKeepsTheList() async throws {
        let summary = try ApplicationSummary(application: makeApplication(), dedicationCount: 0)
        let viewModel = ApplicationsListViewModel(
            repository: FlakyApplicationsRepository(failure: .unavailable, summaries: [summary]),
            initialState: .content([summary]))

        await viewModel.load()

        #expect(viewModel.state == .content([summary]))
        #expect(viewModel.actionErrorMessage != nil)
    }

    @Test
    func editorKeepsTheDefaultLanguageOfAnApplicationWithDedications() async throws {
        let application = try makeApplication()
        let summary = try ApplicationSummary(application: application, dedicationCount: 2)
        let viewModel = ApplicationsListViewModel(
            repository: try InMemoryApplicationsRepository(summaries: [summary]),
            initialState: .content([summary]))
        let editor = viewModel.editorViewModel(application: application)

        editor.removeLanguage(application.defaultLanguage.value)

        #expect(editor.isDefaultLanguageLocked)
        #expect(editor.supportedLanguages.contains(application.defaultLanguage.value))
        #expect(editor.errorMessage != nil)
    }

    @Test
    func editorNamesATakenBundleIdentifier() async throws {
        let repository = try InMemoryApplicationsRepository(applications: [makeApplication()])
        let editor = ApplicationEditorViewModel(application: nil, repository: repository)
        editor.applicationID = "another-app"
        editor.name = "Another"
        editor.bundleIdentifier = try makeApplication().bundleIdentifier
        editor.languageInput = "en"

        let isSaved = await editor.save()

        #expect(!isSaved)
        #expect(editor.errorMessage == "Another application already uses this bundle identifier.")
    }

    @Test
    func aLanguageThatHasTextCannotBeRemoved() async throws {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        let application = try makeApplication(additionalLanguages: [hebrew])
        let repository = try InMemoryApplicationsRepository(applications: [application])
        let records = try InMemoryDedicationRecordsRepository(applications: repository)
        let content = try DedicationContent(
            typeId: DedicationTypeID("memorial"),
            translations: [
                english: DedicationTranslation(title: "In memory of", name: "Example"),
                hebrew: DedicationTranslation(title: "לעילוי נשמת", name: "דוגמה"),
            ],
            isFeatured: false,
            placements: [.splash],
            schedule: .permanent
        )
        let editor = ApplicationEditorViewModel(
            application: application, repository: repository, records: records)
        // A text added after the editor opened is still found when saving.
        _ = try await records.create(
            content, id: DedicationID("dedication"), applicationId: application.id)
        let removed = hebrew.value
        editor.removeLanguage(removed)

        #expect(!(await editor.save()))
        #expect(editor.errorMessage?.contains(removed) == true)

        let reopened = ApplicationEditorViewModel(
            application: application, repository: repository, records: records)
        await reopened.loadLanguagesInUse()
        reopened.removeLanguage(removed)

        #expect(reopened.supportedLanguages.contains(removed))
        #expect(reopened.errorMessage != nil)
    }

    @Test
    func editorSavesPresentationSettings() async throws {
        let application = try makeApplication()
        let repository = try InMemoryApplicationsRepository(applications: [application])
        let editor = ApplicationEditorViewModel(application: application, repository: repository)
        #expect(!editor.limitsFeatured)

        editor.showsDescription = false
        editor.limitsFeatured = true
        editor.featuredLimit = 5
        #expect(await editor.save())

        let saved = try await repository.application(id: application.id).presentation
        #expect(saved.showsTypeTitle)
        #expect(!saved.showsDescription)
        #expect(saved.featuredLimit == 5)
    }

    @Test
    func editorCreatesApplicationWithSupportedDefaultLanguage() async throws {
        let repository = try InMemoryApplicationsRepository()
        let viewModel = ApplicationEditorViewModel(application: nil, repository: repository)
        viewModel.applicationID = "new-app"
        viewModel.name = "New App"
        viewModel.bundleIdentifier = "com.example.new-app"
        viewModel.languageInput = "en"
        #expect(viewModel.addLanguage())
        viewModel.languageInput = "he"
        #expect(viewModel.addLanguage())
        viewModel.defaultLanguage = "he"

        #expect(await viewModel.save())

        let stored = try await repository.application(id: ApplicationID("new-app"))
        #expect(stored.name == "New App")
        #expect(stored.supportedLanguages.map(\.value) == ["en", "he"])
        #expect(stored.defaultLanguage.value == "he")
    }

    @Test
    func editorRejectsDuplicateApplicationID() async throws {
        let existing = try makeApplication()
        let repository = try InMemoryApplicationsRepository(applications: [existing])
        let viewModel = ApplicationEditorViewModel(application: nil, repository: repository)
        viewModel.applicationID = existing.id.value
        viewModel.name = "Replacement"
        viewModel.bundleIdentifier = "com.example.replacement"
        viewModel.languageInput = "en"
        viewModel.addLanguage()

        #expect(!(await viewModel.save()))
        #expect(viewModel.errorMessage == "An application with this ID already exists.")
        #expect(try await repository.application(id: existing.id) == existing)
    }

    @Test
    func editorValidatesRequiredFieldsBeforeWriting() async throws {
        let repository = try InMemoryApplicationsRepository()
        let viewModel = ApplicationEditorViewModel(application: nil, repository: repository)

        #expect(!(await viewModel.save()))
        #expect(viewModel.errorMessage == "Enter an application name.")
        #expect(try await repository.applications().isEmpty)
    }

    @Test
    func editorRequiresDefaultLanguageToBeSupported() async throws {
        let repository = try InMemoryApplicationsRepository()
        let viewModel = ApplicationEditorViewModel(application: nil, repository: repository)
        viewModel.applicationID = "new-app"
        viewModel.name = "New App"
        viewModel.bundleIdentifier = "com.example.new-app"
        viewModel.languageInput = "en"
        viewModel.addLanguage()
        viewModel.defaultLanguage = "he"

        #expect(!(await viewModel.save()))
        #expect(
            viewModel.errorMessage == "The default language must be one of the supported languages."
        )
    }

    @Test
    func editorKeepsApplicationIDImmutableDuringUpdate() async throws {
        let existing = try makeApplication()
        let repository = try InMemoryApplicationsRepository(applications: [existing])
        let viewModel = ApplicationEditorViewModel(
            application: existing,
            repository: repository
        )
        viewModel.applicationID = "changed-id"
        viewModel.name = "Updated Name"

        #expect(await viewModel.save())

        let stored = try await repository.application(id: existing.id)
        #expect(stored.id == existing.id)
        #expect(stored.name == "Updated Name")
        await #expect(throws: RepositoryError.notFound(resource: .application, id: "changed-id")) {
            try await repository.application(id: ApplicationID("changed-id"))
        }
    }

    private func makeApplication(
        id: String = "sample-app",
        name: String = "Sample App",
        bundleIdentifier: String = "com.example.sample",
        additionalLanguages: [LanguageIdentifier] = []
    ) throws -> Application {
        let english = try LanguageIdentifier("en")
        return try Application(
            id: ApplicationID(id),
            name: name,
            bundleIdentifier: bundleIdentifier,
            supportedLanguages: [english] + additionalLanguages,
            defaultLanguage: english,
            isActive: true,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

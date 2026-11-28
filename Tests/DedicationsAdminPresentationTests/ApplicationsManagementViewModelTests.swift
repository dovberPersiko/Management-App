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
            activeDedicationCount: 7,
            featuredDedicationCount: 2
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
            activeDedicationCount: 1,
            featuredDedicationCount: 0
        )
        let second = try ApplicationSummary(
            application: makeApplication(
                id: "prayer-app",
                name: "Community Prayers",
                bundleIdentifier: "org.example.prayers"
            ),
            activeDedicationCount: 2,
            featuredDedicationCount: 1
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
            activeDedicationCount: 5,
            featuredDedicationCount: 3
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
        #expect(updated.activeDedicationCount == 5)
        #expect(updated.featuredDedicationCount == 3)
        #expect(try await repository.application(id: application.id) == updated.application)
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
        bundleIdentifier: String = "com.example.sample"
    ) throws -> Application {
        let english = try LanguageIdentifier("en")
        return try Application(
            id: ApplicationID(id),
            name: name,
            bundleIdentifier: bundleIdentifier,
            supportedLanguages: [english],
            defaultLanguage: english,
            isActive: true,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

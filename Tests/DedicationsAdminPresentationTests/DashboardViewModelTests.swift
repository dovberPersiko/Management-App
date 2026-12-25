import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Foundation
import Testing

@MainActor
struct DashboardViewModelTests {
    @Test
    func countsApplicationsDedicationsAndTypes() async throws {
        let repository = try InMemoryApplicationsRepository(summaries: [
            try summary(id: "first", isActive: true, dedications: 3),
            try summary(id: "second", isActive: false, dedications: 4),
        ])
        let viewModel = try makeViewModel(applications: repository)

        await viewModel.load()

        guard case let .content(counts) = viewModel.state else {
            Issue.record("Expected counts, got \(viewModel.state).")
            return
        }
        #expect(counts.applicationCount == 2)
        #expect(counts.activeApplicationCount == 1)
        #expect(counts.dedicationCount == 7)
        #expect(counts.typeCount == 0)
    }

    @Test
    func isEmptyWithoutApplicationsAndTypes() async throws {
        let viewModel = try makeViewModel(applications: try InMemoryApplicationsRepository())

        await viewModel.load()

        #expect(viewModel.state == .empty)
    }

    @Test
    func showsOfflineAndRecoversOnRetry() async throws {
        let applications = FlakyApplicationsRepository(
            failure: .unavailable,
            summaries: [try summary(id: "first", isActive: true, dedications: 1)]
        )
        let viewModel = try makeViewModel(applications: applications)

        await viewModel.load()
        #expect(viewModel.state == .offline)

        await viewModel.load()
        guard case .content = viewModel.state else {
            Issue.record("Expected counts, got \(viewModel.state).")
            return
        }
    }

    @Test
    func listShowsOfflineAndRecoversOnRetry() async throws {
        let expected = try summary(id: "first", isActive: true, dedications: 1)
        let viewModel = ApplicationsListViewModel(
            repository: FlakyApplicationsRepository(failure: .unavailable, summaries: [expected])
        )

        await viewModel.load()
        #expect(viewModel.state == .offline)

        await viewModel.load()
        #expect(viewModel.state == .content([expected]))
    }

    @Test
    func reportsOtherFailuresWithTheirMessage() async throws {
        let viewModel = try makeViewModel(
            applications: FlakyApplicationsRepository(failure: .forbidden, summaries: [])
        )

        await viewModel.load()

        #expect(viewModel.state == .failure("forbidden"))
    }

    private func makeViewModel(
        applications: any ApplicationsRepository
    ) throws -> DashboardViewModel {
        DashboardViewModel(
            applications: applications,
            types: try InMemoryDedicationTypesRepository(),
            errorMessageProvider: { "\($0)" }
        )
    }

    private func summary(
        id: String,
        isActive: Bool,
        dedications: Int
    ) throws -> ApplicationSummary {
        let english = try LanguageIdentifier("en")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return try ApplicationSummary(
            application: Application(
                id: ApplicationID(id),
                name: id,
                bundleIdentifier: "com.example.\(id)",
                supportedLanguages: [english],
                defaultLanguage: english,
                isActive: isActive,
                createdAt: date,
                updatedAt: date
            ),
            dedicationCount: dedications
        )
    }
}

import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Foundation
import Testing

@MainActor
struct DedicationsViewModelTests {
    @Test
    func searchAndFiltersWorkTogetherOnFiveHundredDedications() async throws {
        // Every 2nd is "healing", every 3rd featured, every 5th published, every 7th "Levi".
        let records = try (0..<500).map { number in
            var record = try record(
                number,
                name: number % 7 == 0 ? "Levi \(number)" : "Cohen \(number)",
                type: number % 2 == 0 ? "healing" : "memorial",
                isFeatured: number % 3 == 0
            )
            if number % 5 == 0 {
                record = try record.publishing(in: application(), at: record.createdAt)
            }
            return record
        }
        let viewModel = try viewModel(records: records)
        await viewModel.load()
        #expect(viewModel.visibleRecords.count == 500)

        viewModel.searchText = " levi "
        viewModel.typeFilter = try DedicationTypeID("healing")
        viewModel.statusFilter = .published
        viewModel.prominenceFilter = .featured

        let expected = (0..<500)
            .filter { $0 % 7 == 0 && $0 % 2 == 0 && $0 % 5 == 0 && $0 % 3 == 0 }
            .map { "record-\($0)" }
        #expect(!expected.isEmpty)
        #expect(viewModel.visibleRecords.map(\.id.value) == expected)

        viewModel.prominenceFilter = .regular
        #expect(viewModel.visibleRecords.allSatisfy { !$0.draft.isFeatured })
        viewModel.clearFilters()
        #expect(viewModel.visibleRecords.count == 500)
    }

    @Test
    func reorderingPersistsAndIsOffWhileFiltering() async throws {
        let records = try (0..<3).map { try record($0) }
        let viewModel = try viewModel(records: records)
        await viewModel.load()

        viewModel.searchText = "name"
        await viewModel.move(fromOffsets: [2], toOffset: 0)
        viewModel.clearFilters()
        #expect(viewModel.visibleRecords.map(\.id.value) == ["record-0", "record-1", "record-2"])

        await viewModel.move(fromOffsets: [2], toOffset: 0)
        let expected = ["record-2", "record-0", "record-1"]
        #expect(viewModel.visibleRecords.map(\.id.value) == expected)
        await viewModel.load()
        #expect(viewModel.visibleRecords.map(\.id.value) == expected)
    }

    @Test
    func aDeletedDedicationCanBeRestoredOrRemoved() async throws {
        let published = try record(0).publishing(
            in: application(), at: Date(timeIntervalSince1970: 1_700_000_000))
        let viewModel = try viewModel(records: [published])
        await viewModel.load()

        await viewModel.delete(published)
        #expect(viewModel.visibleRecords.isEmpty)
        var deleted = try #require(viewModel.deletedRecords.first)

        await viewModel.restore(deleted)
        let restored = try #require(viewModel.visibleRecords.first)
        #expect(restored.status == .unpublished)
        #expect(restored.publicContent == nil)

        await viewModel.delete(restored)
        deleted = try #require(viewModel.deletedRecords.first)
        await viewModel.deletePermanently(deleted)
        #expect(viewModel.records.isEmpty)
        #expect(viewModel.actionErrorMessage == nil)
    }

    @Test
    func aStaleDeletionIsRefusedAndTheListReloads() async throws {
        let original = try record(0)
        let viewModel = try viewModel(records: [original])
        await viewModel.load()
        await viewModel.delete(original)
        await viewModel.restore(try #require(viewModel.deletedRecords.first))

        await viewModel.delete(original)

        #expect(viewModel.actionErrorMessage != nil)
        #expect(viewModel.visibleRecords.count == 1)
    }

    @Test
    func duplicatingAddsADraftAtTheEnd() async throws {
        let published = try record(0).publishing(
            in: application(), at: Date(timeIntervalSince1970: 1_700_000_000))
        let viewModel = try viewModel(records: [published, try record(1)])
        await viewModel.load()

        await viewModel.duplicate(published)

        let copy = try #require(viewModel.visibleRecords.last)
        #expect(viewModel.visibleRecords.count == 3)
        #expect(copy.id != published.id)
        #expect(copy.status == .draft)
        #expect(copy.draft == published.draft)
    }

    @Test
    func copyingShowsWhatWillBeMissingAndCopiesOnlySharedText() async throws {
        let target = try application(id: "other", languages: ["he", "fr"])
        let source = try record(0)
        let plan = DedicationCopyPlan(content: source.draft, target: target)
        #expect(plan.canCopy)
        #expect(plan.missingLanguages.map(\.value) == ["fr"])
        #expect(plan.droppedLanguages.map(\.value) == ["en"])
        #expect(!plan.lacksDefaultLanguage)

        let french = try application(id: "french", languages: ["fr"])
        #expect(!DedicationCopyPlan(content: source.draft, target: french).canCopy)

        let viewModel = try viewModel(records: [source], others: [target])
        await viewModel.load()
        #expect(viewModel.copyTargets.map(\.id) == [target.id])
        #expect(await viewModel.copy(source, to: target.id))

        await viewModel.select(applicationID: target.id)
        let copy = try #require(viewModel.visibleRecords.first)
        #expect(copy.draft.translations.keys.map(\.value) == ["he"])
        #expect(copy.status == .draft)
    }

    @Test
    func aCopyThatWasMadeIsReportedEvenIfTheReloadFails() async throws {
        let target = try application(id: "other")
        let applications = try InMemoryApplicationsRepository(
            applications: [application(), target])
        let source = try record(0)
        let base = try InMemoryDedicationRecordsRepository(
            applications: applications, records: [source])
        let repository = FlakyDedicationRecordsRepository(base: base)
        let viewModel = DedicationsViewModel(
            records: repository,
            applications: applications,
            types: try InMemoryDedicationTypesRepository()
        )
        await viewModel.load()
        await repository.failReads()

        #expect(await viewModel.copy(source, to: target.id))

        #expect(viewModel.actionErrorMessage != nil)
        #expect(await base.records(applicationId: target.id).count == 1)
        #expect(viewModel.visibleRecords == [source])
    }

    @Test
    func anotherApplicationCanBeChosenAfterAFailure() async throws {
        let applications = try InMemoryApplicationsRepository(applications: [application()])
        let repository = FlakyDedicationRecordsRepository(
            base: try InMemoryDedicationRecordsRepository(applications: applications))
        await repository.failReads()
        let viewModel = DedicationsViewModel(
            records: repository,
            applications: applications,
            types: try InMemoryDedicationTypesRepository()
        )

        await viewModel.load()

        #expect(viewModel.state == .offline)
        #expect(viewModel.applications.count == 1)
    }

    @Test
    func withoutApplicationsThereIsNothingToList() async throws {
        let applications = try InMemoryApplicationsRepository()
        let viewModel = DedicationsViewModel(
            records: try InMemoryDedicationRecordsRepository(applications: applications),
            applications: applications,
            types: try InMemoryDedicationTypesRepository()
        )

        await viewModel.load()

        #expect(viewModel.state == .noApplications)
    }

    private func viewModel(
        records: [DedicationRecord],
        others: [Application] = []
    ) throws -> DedicationsViewModel {
        let applications = try InMemoryApplicationsRepository(
            applications: [application()] + others)
        return DedicationsViewModel(
            records: try InMemoryDedicationRecordsRepository(
                applications: applications, records: records),
            applications: applications,
            types: try InMemoryDedicationTypesRepository()
        )
    }

    /// Named so that the source application sorts first.
    private func application(
        id: String = "app",
        languages: [String] = ["en", "he"]
    ) throws -> Application {
        let supported = try languages.map { try LanguageIdentifier($0) }
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return try Application(
            id: ApplicationID(id),
            name: id,
            bundleIdentifier: "com.example.\(id)",
            supportedLanguages: supported,
            defaultLanguage: supported[0],
            isActive: true,
            createdAt: date,
            updatedAt: date
        )
    }

    private func record(
        _ number: Int,
        name: String = "Name",
        type: String = "memorial",
        isFeatured: Bool = false
    ) throws -> DedicationRecord {
        let translation = try DedicationTranslation(title: "In memory of", name: name)
        return try DedicationRecord(
            newDraft: DedicationContent(
                typeId: DedicationTypeID(type),
                translations: [
                    try LanguageIdentifier("en"): translation,
                    try LanguageIdentifier("he"): translation,
                ],
                isFeatured: isFeatured,
                placements: [.dedicationsScreen],
                schedule: .permanent
            ),
            id: DedicationID("record-\(number)"),
            applicationId: ApplicationID("app"),
            sortOrder: number * DisplayOrder.spacing,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

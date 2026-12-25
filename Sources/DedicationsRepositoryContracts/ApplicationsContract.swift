import DedicationsDomain
import Testing

/// The behavior every `ApplicationsObserving` repository must have.
public enum ApplicationsContract: String, CaseIterable, Sendable {
    case createsAndRefusesReuse
    case refusesATakenBundleIdentifier
    case replacesOnSave
    case deletesAndReportsMissing
    case emitsChanges

    /// Creates the repository under test.
    public typealias MakeRepository = @Sendable () async throws -> any ApplicationsObserving

    /// Runs this scenario and records an issue for every broken expectation.
    public func verify(_ makeRepository: MakeRepository) async throws {
        let repository = try await makeRepository()
        let application = try ContractFixtures.application(languages: ["he"])

        switch self {
        case .createsAndRefusesReuse:
            try await repository.create(application)
            // A backend may set the audit dates itself, so they are not compared.
            let created = try await repository.application(id: application.id)
            #expect(created.name == application.name)
            #expect(created.bundleIdentifier == application.bundleIdentifier)
            #expect(created.supportedLanguages == application.supportedLanguages)
            #expect(created.defaultLanguage == application.defaultLanguage)
            #expect(created.isActive == application.isActive)
            await #expect(throws: RepositoryError.self) {
                try await repository.create(application)
            }

        case .refusesATakenBundleIdentifier:
            try await repository.create(application)
            let other = try ContractFixtures.application(languages: ["he"])
            let taken = try Application(
                id: other.id,
                name: other.name,
                bundleIdentifier: application.bundleIdentifier.uppercased(),
                supportedLanguages: other.supportedLanguages,
                defaultLanguage: other.defaultLanguage,
                isActive: true,
                createdAt: other.createdAt,
                updatedAt: other.updatedAt
            )
            let conflict = RepositoryError.conflict(
                resource: .bundleIdentifier, id: taken.bundleIdentifier)
            await #expect(throws: conflict) {
                try await repository.create(taken)
            }
            // Changing to a taken identifier is refused too.
            try await repository.create(other)
            await #expect(throws: conflict) {
                try await repository.save(taken)
            }

        case .replacesOnSave:
            try await repository.create(application)
            let renamed = try Application(
                id: application.id,
                name: "Renamed",
                bundleIdentifier: application.bundleIdentifier,
                supportedLanguages: application.supportedLanguages,
                defaultLanguage: application.defaultLanguage,
                isActive: false,
                createdAt: application.createdAt,
                updatedAt: application.updatedAt.addingTimeInterval(1)
            )
            try await repository.save(renamed)
            let stored = try await repository.application(id: application.id)
            #expect(stored.name == "Renamed")
            #expect(!stored.isActive)

        case .deletesAndReportsMissing:
            try await repository.create(application)
            try await repository.deleteApplication(id: application.id)
            await #expect(throws: RepositoryError.self) {
                try await repository.application(id: application.id)
            }
            #expect(
                try await !repository.applicationSummaries().contains { $0.id == application.id })

        case .emitsChanges:
            var changes = await repository.applicationSummaryChanges().makeAsyncIterator()
            _ = try await ContractFixtures.snapshot(from: &changes) { summaries in
                !summaries.contains { $0.id == application.id }
            }
            try await repository.create(application)
            _ = try await ContractFixtures.snapshot(from: &changes) { summaries in
                summaries.contains { $0.id == application.id }
            }
        }
    }
}

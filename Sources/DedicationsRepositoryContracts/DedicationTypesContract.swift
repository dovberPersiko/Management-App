import DedicationsDomain
import Testing

/// The behavior every `DedicationTypesObserving` repository must have.
public enum DedicationTypesContract: String, CaseIterable, Sendable {
    case savesAndReplaces
    case ordersBySortOrder
    case deletesAndReportsMissing
    case emitsChanges

    /// Creates the repository under test.
    public typealias MakeRepository = @Sendable () async throws -> any DedicationTypesObserving

    /// Runs this scenario and records an issue for every broken expectation.
    public func verify(_ makeRepository: MakeRepository) async throws {
        let repository = try await makeRepository()
        let first = try type(sortOrder: 1)
        let second = try type(sortOrder: 2)

        switch self {
        case .savesAndReplaces:
            try await repository.save(first)
            let replaced = try DedicationType(
                id: first.id,
                localizedTitles: first.localizedTitles,
                sortOrder: 5,
                isActive: false
            )
            try await repository.save(replaced)
            #expect(try await repository.dedicationType(id: first.id) == replaced)

        case .ordersBySortOrder:
            try await repository.save(second)
            try await repository.save(first)
            let mine = try await repository.dedicationTypes()
                .map(\.id)
                .filter { [first.id, second.id].contains($0) }
            #expect(mine == [first.id, second.id])

        case .deletesAndReportsMissing:
            try await repository.save(first)
            try await repository.deleteDedicationType(id: first.id)
            await #expect(throws: RepositoryError.self) {
                try await repository.dedicationType(id: first.id)
            }

        case .emitsChanges:
            var changes = await repository.dedicationTypeChanges().makeAsyncIterator()
            _ = try await ContractFixtures.snapshot(from: &changes) { types in
                !types.contains { $0.id == first.id }
            }
            try await repository.save(first)
            _ = try await ContractFixtures.snapshot(from: &changes) { $0.contains(first) }
        }
    }

    private func type(sortOrder: Int) throws -> DedicationType {
        try DedicationType(
            id: DedicationTypeID(ContractFixtures.uniqueIdentifier("type")),
            localizedTitles: [LanguageIdentifier("he"): "לעילוי נשמת"],
            sortOrder: sortOrder,
            isActive: true
        )
    }
}

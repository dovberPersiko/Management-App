import DedicationsDomain
import Testing

/// The behavior every `DedicationTypesObserving` repository must have.
public enum DedicationTypesContract: String, CaseIterable, Sendable {
    case savesAndReplaces
    case ordersBySortOrder
    case deletesAndReportsMissing
    case movesByPosition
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
            let stored = try await repository.dedicationType(id: first.id)
            #expect(!stored.isActive)
            #expect(try await repository.referenceCounts()[first.id] == 0)
            // Only a move changes the position.
            #expect(stored.sortOrder == first.sortOrder)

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

        case .movesByPosition:
            let third = try type(sortOrder: 3)
            for value in [first, second, third] {
                try await repository.save(value)
            }
            let mine = [first.id, second.id, third.id]
            func order() async throws -> [DedicationTypeID] {
                try await repository.dedicationTypes().map(\.id).filter(mine.contains)
            }
            try await repository.moveDedicationType(id: third.id, after: nil)
            #expect(try await order() == [third.id, first.id, second.id])
            try await repository.moveDedicationType(id: third.id, after: first.id)
            #expect(try await order() == [first.id, third.id, second.id])
            let moved = try await repository.dedicationType(id: third.id)
            #expect(moved.localizedTitles == third.localizedTitles)
            await #expect(throws: RepositoryError.self) {
                try await repository.moveDedicationType(
                    id: DedicationTypeID("missing"), after: nil)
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

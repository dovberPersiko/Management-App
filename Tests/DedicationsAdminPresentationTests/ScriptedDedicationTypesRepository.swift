import DedicationsDomain
import DedicationsTestSupport

/// An in-memory types repository that can fail reads, or refuse a deletion as for a type in use.
actor ScriptedDedicationTypesRepository: DedicationTypesRepository {
    private let base: InMemoryDedicationTypesRepository
    private var readFailure: RepositoryError?
    private var isInUse = false

    init(_ types: [DedicationType] = []) throws {
        base = try InMemoryDedicationTypesRepository(dedicationTypes: types)
    }

    func failReads(with error: RepositoryError?) {
        readFailure = error
    }

    func refuseDeletion() {
        isInUse = true
    }

    func dedicationTypes() async throws -> [DedicationType] {
        if let readFailure {
            throw readFailure
        }
        return try await base.dedicationTypes()
    }

    func referenceCounts() async throws -> [DedicationTypeID: Int] {
        try await base.referenceCounts()
    }

    func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
        try await base.dedicationType(id: id)
    }

    func save(_ dedicationType: DedicationType) async throws {
        try await base.save(dedicationType)
    }

    func deleteDedicationType(id: DedicationTypeID) async throws {
        if isInUse {
            throw RepositoryError.conflict(resource: .dedicationType, id: id.value)
        }
        try await base.deleteDedicationType(id: id)
    }

    func moveDedicationType(
        id: DedicationTypeID,
        after anchor: DedicationTypeID?
    ) async throws {
        try await base.moveDedicationType(id: id, after: anchor)
    }
}

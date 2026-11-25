import DedicationsDomain

/// Actor-backed administrative dedications repository.
public actor InMemoryDedicationsRepository: DedicationsRepository {
    private var storage: [DedicationStorageKey: Dedication]

    /// Creates a repository seeded with dedications.
    public init(dedications: [Dedication] = []) throws {
        var storage: [DedicationStorageKey: Dedication] = [:]
        for dedication in dedications {
            let key = DedicationStorageKey(
                applicationId: dedication.applicationId,
                dedicationId: dedication.id
            )
            guard storage.updateValue(dedication, forKey: key) == nil else {
                throw RepositoryError.conflict(
                    resource: .dedication,
                    id: key.repositoryIdentifier
                )
            }
        }
        self.storage = storage
    }

    /// Returns an application's dedications in configured order.
    public func dedications(applicationId: ApplicationID) async throws -> [Dedication] {
        storage.values
            .filter { $0.applicationId == applicationId }
            .sorted(by: Self.isOrderedBefore)
    }

    /// Returns one dedication or throws when it does not exist.
    public func dedication(
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> Dedication {
        let key = DedicationStorageKey(applicationId: applicationId, dedicationId: id)
        guard let dedication = storage[key] else {
            throw RepositoryError.notFound(
                resource: .dedication,
                id: key.repositoryIdentifier
            )
        }
        return dedication
    }

    /// Creates or replaces an in-memory dedication.
    public func save(_ dedication: Dedication) async throws {
        let key = DedicationStorageKey(
            applicationId: dedication.applicationId,
            dedicationId: dedication.id
        )
        storage[key] = dedication
    }

    /// Deletes an in-memory dedication or throws when it does not exist.
    public func deleteDedication(
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws {
        let key = DedicationStorageKey(applicationId: applicationId, dedicationId: id)
        guard storage.removeValue(forKey: key) != nil else {
            throw RepositoryError.notFound(
                resource: .dedication,
                id: key.repositoryIdentifier
            )
        }
    }

    private static func isOrderedBefore(_ lhs: Dedication, _ rhs: Dedication) -> Bool {
        if lhs.sortOrder == rhs.sortOrder {
            lhs.id.value < rhs.id.value
        } else {
            lhs.sortOrder < rhs.sortOrder
        }
    }
}

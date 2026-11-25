import DedicationsDomain

/// Actor-backed repository for dynamic dedication types.
public actor InMemoryDedicationTypesRepository: DedicationTypesRepository {
    private var storage: [DedicationTypeID: DedicationType]

    /// Creates a repository seeded with dedication types.
    public init(dedicationTypes: [DedicationType] = []) throws {
        var storage: [DedicationTypeID: DedicationType] = [:]
        for dedicationType in dedicationTypes {
            guard storage.updateValue(dedicationType, forKey: dedicationType.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .dedicationType,
                    id: dedicationType.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Returns dedication types in configured order.
    public func dedicationTypes() async throws -> [DedicationType] {
        storage.values.sorted { lhs, rhs in
            if lhs.sortOrder == rhs.sortOrder {
                lhs.id.value < rhs.id.value
            } else {
                lhs.sortOrder < rhs.sortOrder
            }
        }
    }

    /// Returns one dedication type or throws when it does not exist.
    public func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
        guard let dedicationType = storage[id] else {
            throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
        }
        return dedicationType
    }

    /// Creates or replaces an in-memory dedication type.
    public func save(_ dedicationType: DedicationType) async throws {
        storage[dedicationType.id] = dedicationType
    }

    /// Deletes an in-memory dedication type or throws when it does not exist.
    public func deleteDedicationType(id: DedicationTypeID) async throws {
        guard storage.removeValue(forKey: id) != nil else {
            throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
        }
    }
}

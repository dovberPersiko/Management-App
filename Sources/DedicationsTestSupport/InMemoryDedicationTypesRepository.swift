import DedicationsDomain
import Foundation

/// Actor-backed repository for dynamic dedication types.
public actor InMemoryDedicationTypesRepository: DedicationTypesObserving {
    private var storage: [DedicationTypeID: DedicationType]
    private var observers = ObserverRegistry<Bool, [DedicationType]>()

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
        orderedTypes()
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
        observers.send(orderedTypes(), to: true)
    }

    /// Deletes an in-memory dedication type or throws when it does not exist.
    public func deleteDedicationType(id: DedicationTypeID) async throws {
        guard storage.removeValue(forKey: id) != nil else {
            throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
        }
        observers.send(orderedTypes(), to: true)
    }

    /// Moves a type within the list.
    public func moveDedicationType(
        id: DedicationTypeID,
        after anchor: DedicationTypeID?
    ) async throws {
        for required in [id, anchor].compactMap(\.self) where storage[required] == nil {
            throw RepositoryError.notFound(resource: .dedicationType, id: required.value)
        }
        let changes = DisplayOrder.positions(
            moving: id,
            after: anchor,
            in: orderedTypes().map { (id: $0.id, position: $0.sortOrder) }
        )
        for (changed, position) in changes {
            guard let type = storage[changed] else {
                continue
            }
            storage[changed] = try DedicationType(
                id: type.id,
                localizedTitles: type.localizedTitles,
                sortOrder: position,
                isActive: type.isActive
            )
        }
        observers.send(orderedTypes(), to: true)
    }

    /// Emits the types now and after each change.
    public func dedicationTypeChanges() -> AsyncThrowingStream<[DedicationType], any Error> {
        let (stream, continuation) = AsyncThrowingStream<[DedicationType], any Error>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let token = UUID()
        observers.add(token, key: true) { continuation.yield($0) }
        continuation.onTermination = { _ in Task { await self.removeObserver(token) } }
        continuation.yield(orderedTypes())
        return stream
    }

    private func orderedTypes() -> [DedicationType] {
        storage.values.sorted { lhs, rhs in
            if lhs.sortOrder == rhs.sortOrder {
                lhs.id.value < rhs.id.value
            } else {
                lhs.sortOrder < rhs.sortOrder
            }
        }
    }

    private func removeObserver(_ token: UUID) {
        observers.remove(token)
    }
}

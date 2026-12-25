import DedicationsDomain
import Foundation

/// Actor-backed repository for dynamic dedication types.
public actor InMemoryDedicationTypesRepository: DedicationTypesObserving {
    private var storage: [DedicationTypeID: DedicationType]
    private let references: [DedicationTypeID: Int]
    private var observers = ObserverRegistry<Bool, [DedicationType]>()

    /// Creates a repository seeded with dedication types. `references` gives the number of
    /// dedications that use a type; it is fixed, since records are stored elsewhere.
    public init(
        dedicationTypes: [DedicationType] = [],
        references: [DedicationTypeID: Int] = [:]
    ) throws {
        self.references = references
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

    /// Returns the seeded numbers, and zero for every other type.
    public func referenceCounts() async throws -> [DedicationTypeID: Int] {
        storage.keys.reduce(into: [:]) { counts, id in
            counts[id] = references[id] ?? 0
        }
    }

    /// Returns one dedication type or throws when it does not exist.
    public func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
        guard let dedicationType = storage[id] else {
            throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
        }
        return dedicationType
    }

    /// Creates a type, or replaces everything but the position of an existing one.
    public func save(_ dedicationType: DedicationType) async throws {
        let position = storage[dedicationType.id]?.sortOrder ?? dedicationType.sortOrder
        storage[dedicationType.id] = try dedicationType.moved(to: position)
        observers.send(orderedTypes(), to: true)
    }

    /// Deletes an unused dedication type, or throws when it is in use or does not exist.
    public func deleteDedicationType(id: DedicationTypeID) async throws {
        guard references[id, default: 0] == 0 else {
            throw RepositoryError.conflict(resource: .dedicationType, id: id.value)
        }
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
            storage[changed] = try storage[changed]?.moved(to: position)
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

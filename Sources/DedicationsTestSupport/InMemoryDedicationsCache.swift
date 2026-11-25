import DedicationsDomain

/// Actor-backed dedications cache for deterministic tests.
public actor InMemoryDedicationsCache: DedicationsCache {
    private var storage: [ApplicationID: [PublishedDedication]]

    /// Creates a cache with optional application-keyed entries.
    public init(storage: [ApplicationID: [PublishedDedication]] = [:]) {
        self.storage = storage
    }

    /// Returns an in-memory cache entry when one exists.
    public func cachedDedications(
        applicationId: ApplicationID
    ) async throws -> [PublishedDedication]? {
        storage[applicationId]
    }

    /// Replaces one application's in-memory cache entry.
    public func store(
        _ dedications: [PublishedDedication],
        applicationId: ApplicationID
    ) async throws {
        storage[applicationId] = dedications
    }

    /// Removes one application's in-memory cache entry.
    public func removeDedications(applicationId: ApplicationID) async throws {
        storage[applicationId] = nil
    }
}

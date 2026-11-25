import DedicationsDomain

/// Actor-backed public repository exposing only read operations.
public actor InMemoryPublishedDedicationsRepository: PublishedDedicationsRepository {
    private let dedications: [PublishedDedication]

    /// Creates a public repository with a fixed published snapshot.
    public init(dedications: [PublishedDedication] = []) {
        self.dedications = dedications
    }

    /// Returns the published snapshot for one application in configured order.
    public func publishedDedications(
        applicationId: ApplicationID
    ) async throws -> [PublishedDedication] {
        dedications
            .filter { $0.applicationId == applicationId }
            .sorted { lhs, rhs in
                if lhs.sortOrder == rhs.sortOrder {
                    lhs.id.value < rhs.id.value
                } else {
                    lhs.sortOrder < rhs.sortOrder
                }
            }
    }
}

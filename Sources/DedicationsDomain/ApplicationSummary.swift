/// An application and its precomputed dedication counts for administration lists.
public struct ApplicationSummary: Identifiable, Equatable, Sendable {
    /// The managed application.
    public let application: Application
    /// Number of active dedications owned by the application.
    public let activeDedicationCount: Int
    /// Number of featured dedications owned by the application.
    public let featuredDedicationCount: Int

    /// The application's stable identifier.
    public var id: ApplicationID {
        application.id
    }

    /// Creates a validated application summary.
    public init(
        application: Application,
        activeDedicationCount: Int,
        featuredDedicationCount: Int
    ) throws {
        guard activeDedicationCount >= 0 else {
            throw DomainValidationError.negativeCount(
                field: "application.activeDedicationCount",
                value: activeDedicationCount
            )
        }
        guard featuredDedicationCount >= 0 else {
            throw DomainValidationError.negativeCount(
                field: "application.featuredDedicationCount",
                value: featuredDedicationCount
            )
        }

        self.application = application
        self.activeDedicationCount = activeDedicationCount
        self.featuredDedicationCount = featuredDedicationCount
    }
}

/// An application and its precomputed dedication counts for administration lists.
public struct ApplicationSummary: Identifiable, Equatable, Sendable {
    /// The managed application.
    public let application: Application
    /// Number of dedication records the application owns, including soft-deleted ones.
    public let dedicationCount: Int

    /// The application's stable identifier.
    public var id: ApplicationID {
        application.id
    }

    /// Creates a validated application summary.
    public init(application: Application, dedicationCount: Int) throws {
        guard dedicationCount >= 0 else {
            throw DomainValidationError.negativeCount(
                field: "application.dedicationCount",
                value: dedicationCount
            )
        }

        self.application = application
        self.dedicationCount = dedicationCount
    }
}

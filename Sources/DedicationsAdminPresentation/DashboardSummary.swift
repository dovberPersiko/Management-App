import DedicationsDomain

/// The counts shown on the dashboard.
public struct DashboardSummary: Equatable, Sendable {
    /// Number of applications.
    public let applicationCount: Int
    /// Number of applications that show dedications publicly.
    public let activeApplicationCount: Int
    /// Number of dedication records in all applications, including soft-deleted ones.
    public let dedicationCount: Int
    /// Number of dedication types, including inactive ones.
    public let typeCount: Int

    /// Counts the given applications and types.
    public init(applications: [ApplicationSummary], types: [DedicationType]) {
        applicationCount = applications.count
        activeApplicationCount = applications.count { $0.application.isActive }
        dedicationCount = applications.reduce(0) { $0 + $1.dedicationCount }
        typeCount = types.count
    }
}

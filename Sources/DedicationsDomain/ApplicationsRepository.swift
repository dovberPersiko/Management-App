/// Administrative read and write access to managed applications.
public protocol ApplicationsRepository: Sendable {
    /// Returns every managed application with precomputed dedication counts.
    func applicationSummaries() async throws -> [ApplicationSummary]

    /// Returns every managed application.
    func applications() async throws -> [Application]

    /// Returns one application or throws `RepositoryError.notFound`.
    func application(id: ApplicationID) async throws -> Application

    /// Creates an application or throws `RepositoryError.conflict` when its ID or bundle
    /// identifier is already used.
    func create(_ application: Application) async throws

    /// Creates or replaces an application with the same stable identifier.
    func save(_ application: Application) async throws

    /// Deletes an application with the given stable identifier.
    func deleteApplication(id: ApplicationID) async throws
}

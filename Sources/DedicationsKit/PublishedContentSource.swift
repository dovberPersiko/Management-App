import DedicationsDomain

/// Where public content is read from. `FirestoreRESTSource` reads the real one.
///
/// Failures are thrown as `RepositoryError`.
public protocol PublishedContentSource: Sendable {
    /// The application's public description, or `nil` when it is inactive or unknown.
    func application(_ id: ApplicationID) async throws -> PublishedApplication?

    /// The revision of the public type catalog, empty when there is no catalog yet.
    func catalogRevision() async throws -> String

    /// Every public type.
    func types() async throws -> [PublishedType]

    /// Every public dedication of one application, without type titles.
    func dedications(of id: ApplicationID) async throws -> [PublishedDedication]
}

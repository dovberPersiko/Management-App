/// Administrative read and write access to dedications.
public protocol DedicationsRepository: Sendable {
    /// Returns all dedications owned by one application.
    func dedications(applicationId: ApplicationID) async throws -> [Dedication]

    /// Returns one dedication or throws `RepositoryError.notFound`.
    func dedication(id: DedicationID, applicationId: ApplicationID) async throws -> Dedication

    /// Creates or replaces a dedication with the same stable identifier.
    func save(_ dedication: Dedication) async throws

    /// Deletes a dedication with the given stable identifier.
    func deleteDedication(id: DedicationID, applicationId: ApplicationID) async throws
}

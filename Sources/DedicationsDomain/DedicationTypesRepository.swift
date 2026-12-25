/// Administrative read and write access to dynamic dedication types.
public protocol DedicationTypesRepository: Sendable {
    /// Returns every configured dedication type.
    func dedicationTypes() async throws -> [DedicationType]

    /// Returns one dedication type or throws `RepositoryError.notFound`.
    func dedicationType(id: DedicationTypeID) async throws -> DedicationType

    /// Creates or replaces a dedication type with the same stable identifier.
    func save(_ dedicationType: DedicationType) async throws

    /// Deletes a dedication type with the given stable identifier. A type that a dedication
    /// uses is refused with `RepositoryError.conflict`.
    func deleteDedicationType(id: DedicationTypeID) async throws

    /// Moves a type directly after `anchor`, or to the start when `anchor` is `nil`. Only
    /// positions change, so an edit made elsewhere is kept.
    func moveDedicationType(id: DedicationTypeID, after anchor: DedicationTypeID?) async throws
}

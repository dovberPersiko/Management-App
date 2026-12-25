/// Administrative read and write access to dynamic dedication types.
public protocol DedicationTypesRepository: Sendable {
    /// Returns every configured dedication type.
    func dedicationTypes() async throws -> [DedicationType]

    /// How many dedications use each type.
    func referenceCounts() async throws -> [DedicationTypeID: Int]

    /// Returns one dedication type or throws `RepositoryError.notFound`.
    func dedicationType(id: DedicationTypeID) async throws -> DedicationType

    /// Creates a type, or replaces everything but the position of the existing one with the same
    /// stable identifier. A position changes only through `moveDedicationType`.
    func save(_ dedicationType: DedicationType) async throws

    /// Deletes a dedication type with the given stable identifier. A type that a dedication
    /// uses is refused with `RepositoryError.conflict`.
    func deleteDedicationType(id: DedicationTypeID) async throws

    /// Moves a type directly after `anchor`, or to the start when `anchor` is `nil`. Only
    /// positions change, so an edit made elsewhere is kept.
    func moveDedicationType(id: DedicationTypeID, after anchor: DedicationTypeID?) async throws
}

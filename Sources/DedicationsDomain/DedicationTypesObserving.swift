/// Live dedication types.
public protocol DedicationTypesObserving: DedicationTypesRepository {
    /// Emits the current types and then a new list after each change.
    /// Ending the iteration stops the observation.
    func dedicationTypeChanges() async -> AsyncThrowingStream<[DedicationType], any Error>
}

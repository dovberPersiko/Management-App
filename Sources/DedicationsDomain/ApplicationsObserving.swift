/// Live administrative application summaries.
public protocol ApplicationsObserving: ApplicationsRepository {
    /// Emits the current summaries and then a new list after each change.
    /// Ending the iteration stops the observation.
    func applicationSummaryChanges() async -> AsyncThrowingStream<[ApplicationSummary], any Error>
}

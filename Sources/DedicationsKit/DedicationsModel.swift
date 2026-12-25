import DedicationsDomain
import Observation

/// What a screen of dedications shows. `DedicationsContainer` uses it, and an app with views of
/// its own can too.
@MainActor
@Observable
public final class DedicationsModel {
    /// What to show now.
    public private(set) var selection = DedicationSelection.empty
    /// Whether nothing is known yet: the cache is empty and the first refresh has not ended.
    public private(set) var isLoading = true

    private let client: DedicationsClient
    private let placement: DedicationPlacement

    /// Creates a model for one placement.
    public init(client: DedicationsClient, placement: DedicationPlacement) {
        self.client = client
        self.placement = placement
    }

    /// Keeps `selection` current until the task is cancelled.
    public func follow() async {
        for await selection in await client.selections(for: placement) {
            self.selection = selection
            if !selection.isEmpty {
                isLoading = false
            }
        }
    }

    /// Refreshes now, and then each time the client's minimum interval has passed (at least a
    /// minute), until the task is cancelled.
    public func keepRefreshing() async {
        while !Task.isCancelled {
            await refresh()
            do {
                try await client.pause(max(client.minimumRefreshInterval, .seconds(60)))
            } catch {
                return
            }
        }
    }

    /// Asks the server for changes. A failure leaves what is shown as it was.
    public func refresh() async {
        // Without a connection there is nothing to tell the reader: the cache is shown.
        _ = try? await client.refresh()
        selection = await client.selection(for: placement)
        isLoading = false
    }
}

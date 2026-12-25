import SwiftUI

/// Shown when the server cannot be reached.
struct AdminOfflineStateView: View {
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("state.offline.title", systemImage: "wifi.slash")
        } description: {
            Text("state.offline.description")
        } actions: {
            Button("state.retry", systemImage: "arrow.clockwise", action: retry)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Offline") {
    AdminOfflineStateView {}
}

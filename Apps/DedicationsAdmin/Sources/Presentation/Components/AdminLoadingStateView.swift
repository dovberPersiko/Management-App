import SwiftUI

struct AdminLoadingStateView: View {
    let title: LocalizedStringKey

    var body: some View {
        ProgressView(title)
            .controlSize(.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
    }
}

#Preview("Loading") {
    AdminLoadingStateView(title: "applications.loading")
}

import SwiftUI

struct DedicationsView: View {
    var body: some View {
        NavigationStack {
            AdminFeaturePlaceholderView(
                title: "dedications.placeholder.title",
                systemImage: "text.document",
                description: "dedications.placeholder.description"
            )
            .navigationTitle("dedications.title")
        }
    }
}

#Preview("Dedications") {
    DedicationsView()
}

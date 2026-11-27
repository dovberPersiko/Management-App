import SwiftUI

struct DedicationTypesView: View {
    var body: some View {
        NavigationStack {
            AdminFeaturePlaceholderView(
                title: "types.placeholder.title",
                systemImage: "tag",
                description: "types.placeholder.description"
            )
            .navigationTitle("types.title")
        }
    }
}

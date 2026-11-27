import SwiftUI

struct AdminFeaturePlaceholderView: View {
    let title: LocalizedStringKey
    let systemImage: String
    let description: LocalizedStringKey

    var body: some View {
        ScrollView {
            ContentUnavailableView(
                title,
                systemImage: systemImage,
                description: Text(description)
            )
            .frame(maxWidth: AdminDesign.readableContentWidth)
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

import DedicationsDomain
import SwiftUI

struct DedicationEditorView: View {
    let applicationID: ApplicationID

    var body: some View {
        AdminFeaturePlaceholderView(
            title: "dedication.editor.placeholder.title",
            systemImage: "text.document",
            description: "dedication.editor.placeholder.description"
        )
        .navigationTitle("dedication.editor.title")
        .navigationBarTitleDisplayMode(.inline)
    }
}

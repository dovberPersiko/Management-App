import DedicationsAdminPresentation
import SwiftUI

/// A plain rendering of one dedication. DedicationsKit's components replace it in TASK-20.
struct DedicationPreviewCard: View {
    let preview: DedicationPreview
    let isFeatured: Bool

    var body: some View {
        VStack(spacing: isFeatured ? 12 : 4) {
            if let typeTitle = preview.typeTitle {
                Text(typeTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(preview.title)
                .font(isFeatured ? .title3 : .subheadline)
            Text(preview.name)
                .font(isFeatured ? .largeTitle : .headline)
                .bold()
            if let details = preview.details {
                Text(details)
                    .font(isFeatured ? .body : .footnote)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding()
        .background(.background)
        .accessibilityElement(children: .combine)
    }
}

import DedicationsKit
import SwiftUI

/// A style an app writes for itself, with its own font and color.
struct SerifRowStyle: DedicationRowStyle {
    func makeBody(configuration: DedicationRowConfiguration) -> some View {
        VStack {
            Text(verbatim: configuration.text.title)
                .italic()
            Text(verbatim: configuration.text.name)
                .font(configuration.isFeatured ? .largeTitle : .title2)
        }
        .fontDesign(.serif)
        .foregroundStyle(.indigo)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

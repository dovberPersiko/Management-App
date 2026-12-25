import DedicationsKit
import SwiftUI

struct SampleScreen: View {
    let options: SampleOptions

    var body: some View {
        if let client = DemoClient.make(language: options.language) {
            styled(DedicationsContainer(client: client, placement: .dedicationsScreen))
                .preferredColorScheme(options.isDark ? .dark : .light)
                .dynamicTypeSize(options.usesLargestText ? .accessibility5 : .large)
        }
    }

    @ViewBuilder
    private func styled(_ content: some View) -> some View {
        switch options.style {
        case "card": content.dedicationRowStyle(.card)
        case "serif": content.dedicationRowStyle(SerifRowStyle())
        default: content.dedicationRowStyle(.plain)
        }
    }
}

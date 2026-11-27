import DedicationsDomain
import SwiftUI

struct ApplicationRowView: View {
    let application: Application
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout(alignment: .center))

        layout {
            VStack(alignment: .leading) {
                Text(application.name)
                    .font(.headline)
                Text(application.bundleIdentifier)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Label(
                statusTitle,
                systemImage: application.isActive ? "checkmark.circle.fill" : "pause.circle"
            )
            .font(.subheadline)
            .foregroundStyle(application.isActive ? .green : .secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var statusTitle: LocalizedStringKey {
        application.isActive ? "status.active" : "status.inactive"
    }
}

import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTypeRowView: View {
    let type: DedicationType

    @Environment(\.locale) private var locale

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(type.title(for: locale))
                    .font(.headline)
                if !type.isActive {
                    Text("types.archived")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .frame(minHeight: AdminDesign.minimumTapTarget)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

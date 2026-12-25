import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTypeRowView: View {
    let type: DedicationType
    let referenceCount: Int?

    @Environment(\.locale) private var locale

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(type.title(for: locale))
                    .font(.headline)
                if let referenceCount {
                    Text("types.usage \(referenceCount)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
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

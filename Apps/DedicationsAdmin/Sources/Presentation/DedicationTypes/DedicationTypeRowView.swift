import DedicationsDomain
import SwiftUI

struct DedicationTypeRowView: View {
    let type: DedicationType

    @Environment(\.locale) private var locale

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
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

    /// The title in the interface language, falling back to Hebrew, English, then any.
    private var title: String {
        let wanted = [locale.language.languageCode?.identifier, "he", "en"].compactMap(\.self)
        for language in wanted {
            if let match = type.localizedTitles.first(where: { $0.key.value == language }) {
                return match.value
            }
        }
        return type.localizedTitles.sorted { $0.key < $1.key }.first?.value ?? type.id.value
    }
}

import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTrashRowView: View {
    let record: DedicationRecord
    let language: LanguageIdentifier?
    let isDisabled: Bool
    let restore: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading) {
            Text(record.displayTranslation(preferring: language)?.name ?? record.id.value)
                .font(.headline)
            HStack {
                Button("dedications.restore", action: restore)
                Spacer()
                Button("dedications.remove", role: .destructive, action: remove)
            }
            // Keeps a tap on the row from pressing both buttons.
            .buttonStyle(.borderless)
            .frame(minHeight: AdminDesign.minimumTapTarget)
            .disabled(isDisabled)
        }
    }
}

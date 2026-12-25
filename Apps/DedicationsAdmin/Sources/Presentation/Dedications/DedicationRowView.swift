import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationRowView: View {
    let record: DedicationRecord
    let language: LanguageIdentifier?
    let type: DedicationType?

    @Environment(\.locale) private var locale

    var body: some View {
        let translation = record.displayTranslation(preferring: language)

        VStack(alignment: .leading) {
            Text(translation?.name ?? record.id.value)
                .font(.headline)
            Text(translation?.title ?? type?.title(for: locale) ?? "")
                .font(.subheadline)
            HStack {
                Text(record.status.title)
                if record.draft.isFeatured {
                    Label("dedications.featured", systemImage: "star.fill")
                }
                if record.hasUnpublishedChanges {
                    Text("dedications.unpublishedChanges")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if let timing = DedicationTiming(of: record, at: .now) {
                Group {
                    switch timing {
                    case .startsAt(let date): Text("dedications.startsAt \(formatted(date))")
                    case .endsAt(let date): Text("dedications.endsAt \(formatted(date))")
                    case .ended(let date): Text("dedications.ended \(formatted(date))")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: AdminDesign.minimumTapTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func formatted(_ date: Date) -> String {
        date.formatted(.dateTime.day().month().year().hour().minute().locale(locale))
    }
}

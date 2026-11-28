import DedicationsDomain
import SwiftUI

struct ApplicationRowView: View {
    let summary: ApplicationSummary
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    nameLabel
                    statusLabel
                }
            } else {
                HStack(alignment: .center, spacing: 8) {
                    nameLabel
                    Spacer(minLength: 8)
                    statusLabel
                }
            }

            Text(summary.application.bundleIdentifier)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            let countsLayout =
                dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 20))

            countsLayout {
                dedicationCount(
                    summary.activeDedicationCount,
                    title: "applications.count.active",
                    systemImage: "checkmark.circle"
                )
                dedicationCount(
                    summary.featuredDedicationCount,
                    title: "applications.count.featured",
                    systemImage: "star"
                )
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var nameLabel: some View {
        Text(summary.application.name)
            .font(.headline)
            .lineLimit(1)
    }

    private var statusLabel: some View {
        HStack(spacing: 5) {
            Image(
                systemName: summary.application.isActive
                    ? "checkmark.circle.fill" : "pause.circle"
            )
            Text(statusTitle)
        }
        .font(.subheadline)
        .foregroundStyle(summary.application.isActive ? .green : .secondary)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func dedicationCount(
        _ count: Int,
        title: LocalizedStringKey,
        systemImage: String
    ) -> some View {
        Label {
            HStack(spacing: 4) {
                Text(count, format: .number)
                    .fontWeight(.semibold)
                Text(title)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private var statusTitle: LocalizedStringKey {
        summary.application.isActive ? "status.active" : "status.inactive"
    }
}

import DedicationsDomain
import SwiftUI

struct ApplicationDetailsView: View {
    let summary: ApplicationSummary
    let editApplication: (Application) -> Void

    var body: some View {
        Form {
            Section("application.details.information") {
                LabeledContent("application.name", value: summary.application.name)
                LabeledContent("application.id", value: summary.id.value)
                LabeledContent(
                    "application.bundleIdentifier",
                    value: summary.application.bundleIdentifier
                )
                LabeledContent("application.languages") {
                    Text(
                        summary.application.supportedLanguages
                            .map(\.value)
                            .joined(separator: ", ")
                    )
                }
                LabeledContent(
                    "application.defaultLanguage",
                    value: summary.application.defaultLanguage.value
                )
                LabeledContent("application.status") {
                    Label(
                        statusTitle,
                        systemImage: summary.application.isActive
                            ? "checkmark.circle.fill" : "pause.circle"
                    )
                }
            }

            Section("application.details.dedications") {
                LabeledContent("applications.count.active") {
                    Text(summary.activeDedicationCount, format: .number)
                }
                LabeledContent("applications.count.featured") {
                    Text(summary.featuredDedicationCount, format: .number)
                }
                NavigationLink(value: AdminRoute.dedicationEditor(summary.id)) {
                    Label("dedication.add", systemImage: "plus")
                }
            }
        }
        .navigationTitle("application.details.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(
                    "common.edit",
                    systemImage: "pencil",
                    action: { editApplication(summary.application) }
                )
            }
        }
    }

    private var statusTitle: LocalizedStringKey {
        summary.application.isActive ? "status.active" : "status.inactive"
    }
}

#if DEBUG
    #Preview("Application Details") {
        NavigationStack {
            if let summary = PreviewFixtures.applicationSummaries.first {
                ApplicationDetailsView(summary: summary, editApplication: { _ in })
            }
        }
    }
#endif

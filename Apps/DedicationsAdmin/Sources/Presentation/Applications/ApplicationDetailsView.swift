import DedicationsDomain
import SwiftUI

struct ApplicationDetailsView: View {
    let summary: ApplicationSummary
    let errorMessage: String?
    let isDeleting: Bool
    let editApplication: (Application) -> Void
    let deleteApplication: () -> Void

    @State private var isConfirmingDeletion = false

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
                LabeledContent("applications.count.dedications") {
                    Text(summary.dedicationCount, format: .number)
                }
                NavigationLink(value: AdminRoute.dedicationEditor(summary.id)) {
                    Label("dedication.add", systemImage: "plus")
                }
            }

            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }

            Section {
                Button("application.delete", role: .destructive) {
                    isConfirmingDeletion = true
                }
                .disabled(isDeleting || summary.dedicationCount > 0)
                .frame(minHeight: AdminDesign.minimumTapTarget)
                .confirmationDialog(
                    "application.delete.confirmTitle",
                    isPresented: $isConfirmingDeletion,
                    titleVisibility: .visible
                ) {
                    Button(
                        "application.delete.confirm",
                        role: .destructive,
                        action: deleteApplication
                    )
                } message: {
                    Text("application.delete.confirmMessage")
                }
            } footer: {
                if summary.dedicationCount > 0 {
                    Text("application.delete.blocked")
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
                ApplicationDetailsView(
                    summary: summary,
                    errorMessage: nil,
                    isDeleting: false,
                    editApplication: { _ in },
                    deleteApplication: {}
                )
            }
        }
    }
#endif

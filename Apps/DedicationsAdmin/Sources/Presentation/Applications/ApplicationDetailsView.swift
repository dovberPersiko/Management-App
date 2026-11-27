import DedicationsDomain
import SwiftUI

struct ApplicationDetailsView: View {
    let application: Application?

    var body: some View {
        Group {
            if let application {
                Form {
                    Section("application.details.information") {
                        LabeledContent("application.name", value: application.name)
                        LabeledContent(
                            "application.bundleIdentifier",
                            value: application.bundleIdentifier
                        )
                        LabeledContent("application.languages") {
                            Text(
                                application.supportedLanguages
                                    .map(\.value)
                                    .joined(separator: ", ")
                            )
                        }
                        LabeledContent("application.status") {
                            Label(
                                application.isActive
                                    ? LocalizedStringKey("status.active")
                                    : LocalizedStringKey("status.inactive"),
                                systemImage: application.isActive
                                    ? "checkmark.circle.fill" : "pause.circle"
                            )
                        }
                    }

                    Section("application.details.dedications") {
                        NavigationLink(value: AdminRoute.dedicationEditor(application.id)) {
                            Label("dedication.add", systemImage: "plus")
                        }
                    }

                    Section {
                        Text("application.details.placeholder")
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                AdminFeaturePlaceholderView(
                    title: "application.new.placeholder.title",
                    systemImage: "square.and.pencil",
                    description: "application.new.placeholder.description"
                )
            }
        }
        .navigationTitle(
            application == nil
                ? Text("application.new.title")
                : Text("application.details.title")
        )
        .navigationBarTitleDisplayMode(.inline)
    }
}

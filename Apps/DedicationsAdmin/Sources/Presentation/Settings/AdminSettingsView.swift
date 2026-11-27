import DedicationsDomain
import SwiftUI

struct AdminSettingsView: View {
    let session: AuthenticationSession
    let errorMessage: String?
    let isSubmitting: Bool
    let signOut: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("settings.account") {
                    LabeledContent("settings.email", value: session.email)
                }

                Section("settings.interface") {
                    LabeledContent(
                        "settings.appearance", value: String(localized: "settings.system"))
                    LabeledContent("settings.language", value: String(localized: "settings.system"))
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .accessibilityLabel(errorMessage)
                    }
                }

                Section {
                    Button("auth.signOut", role: .destructive, action: signOut)
                        .disabled(isSubmitting)
                        .frame(
                            maxWidth: .infinity,
                            minHeight: AdminDesign.minimumTapTarget,
                            alignment: .center
                        )
                }
            }
            .navigationTitle("settings.title")
        }
    }
}

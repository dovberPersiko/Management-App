import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct AuthenticatedAdminView: View {
    let session: AuthenticationSession
    @Bindable var viewModel: AuthenticationViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ContentUnavailableView(
                    "Administration Ready",
                    systemImage: "checkmark.shield",
                    description: Text(
                        "Signed in as \(session.email). Business features are not part of this task."
                    )
                )

                if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                        .accessibilityLabel("Authentication error: \(errorMessage)")
                }
            }
            .navigationTitle("Dedications")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sign Out", action: signOut)
                        .disabled(viewModel.isSubmitting)
                }
            }
        }
    }

    private func signOut() {
        Task {
            await viewModel.signOut()
        }
    }
}

import DedicationsAdminPresentation
import SwiftUI

struct AdminSignInView: View {
    @Bindable var viewModel: AuthenticationViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Administrator Login") {
                    TextField("Email", text: $viewModel.email)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("Password", text: $viewModel.password)
                        .textContentType(.password)
                        .submitLabel(.go)
                        .onSubmit(signIn)
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .accessibilityLabel("Authentication error: \(errorMessage)")
                    }
                }

                Section {
                    Button(action: signIn) {
                        HStack {
                            Spacer()
                            if viewModel.isSubmitting {
                                ProgressView()
                            } else {
                                Text("Sign In")
                            }
                            Spacer()
                        }
                    }
                    .disabled(
                        viewModel.isSubmitting
                            || viewModel.email.trimmingCharacters(in: .whitespacesAndNewlines)
                                .isEmpty
                            || viewModel.password.isEmpty
                    )
                }
            }
            .navigationTitle("Dedications Admin")
        }
    }

    private func signIn() {
        Task {
            await viewModel.signIn()
        }
    }
}

import DedicationsAdminPresentation
import SwiftUI

struct AdminSignInView: View {
    @Bindable var viewModel: AuthenticationViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("auth.login.section") {
                    TextField("auth.email", text: $viewModel.email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("auth.password", text: $viewModel.password)
                        .textContentType(.password)
                        .submitLabel(.go)
                        .onSubmit(signIn)
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .accessibilityLabel(errorMessage)
                    }
                }

                Section {
                    Button(action: signIn) {
                        HStack {
                            Spacer()
                            if viewModel.isSubmitting {
                                ProgressView()
                            } else {
                                Text("auth.signIn")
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
                    .frame(minHeight: AdminDesign.minimumTapTarget)
                }
            }
            .navigationTitle("admin.title")
        }
    }

    private func signIn() {
        Task {
            await viewModel.signIn()
        }
    }
}

#if DEBUG
    #Preview("Login — Hebrew RTL") {
        AdminSignInView(
            viewModel: AuthenticationViewModel(
                repository: PreviewAuthenticationRepository()
            )
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
    }
#endif

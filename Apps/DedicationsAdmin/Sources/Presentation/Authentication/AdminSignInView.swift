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
                        .disabled(viewModel.isSubmitting)

                    AdminPasswordField(password: $viewModel.password, onSubmit: signIn)
                        .disabled(viewModel.isSubmitting)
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
                                ProgressView("auth.signingIn")
                            } else {
                                Text("auth.signIn")
                            }
                            Spacer()
                        }
                    }
                    .disabled(!viewModel.canSignIn)
                    .frame(minHeight: AdminDesign.minimumTapTarget)
                }
            }
            .navigationTitle("admin.title")
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            // VoiceOver stays on the field or button, so the new message has to be read out.
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private func signIn() {
        Task {
            await viewModel.signIn()
        }
    }
}

#if DEBUG
    #Preview("Login — English") {
        AdminSignInView(
            viewModel: AuthenticationViewModel(
                repository: PreviewAuthenticationRepository()
            )
        )
    }

    #Preview("Login — Hebrew RTL") {
        AdminSignInView(
            viewModel: AuthenticationViewModel(
                repository: PreviewAuthenticationRepository()
            )
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
    }
#endif

import SwiftUI

struct AdminPasswordField: View {
    @Binding var password: String
    let onSubmit: () -> Void

    @State private var isPasswordVisible = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack {
            Group {
                if isPasswordVisible {
                    TextField("auth.password", text: $password)
                } else {
                    SecureField("auth.password", text: $password)
                }
            }
            .focused($isFocused)
            .textContentType(.password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .onSubmit(onSubmit)

            Button(toggleTitle, systemImage: toggleSystemImage, action: toggleVisibility)
                .labelStyle(.iconOnly)
                .frame(
                    minWidth: AdminDesign.minimumTapTarget,
                    minHeight: AdminDesign.minimumTapTarget
                )
        }
    }

    private var toggleTitle: LocalizedStringKey {
        isPasswordVisible ? "auth.password.hide" : "auth.password.show"
    }

    private var toggleSystemImage: String {
        isPasswordVisible ? "eye.slash" : "eye"
    }

    private func toggleVisibility() {
        isPasswordVisible.toggle()
        isFocused = true
    }
}

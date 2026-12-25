import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// How the application shows its dedications.
struct ApplicationPresentationEditor: View {
    @Bindable var viewModel: ApplicationEditorViewModel

    var body: some View {
        Section("application.editor.presentation") {
            Toggle("application.presentation.typeTitle", isOn: $viewModel.showsTypeTitle)
            Toggle("application.presentation.description", isOn: $viewModel.showsDescription)
            Toggle("application.presentation.limitFeatured", isOn: $viewModel.limitsFeatured)

            if viewModel.limitsFeatured {
                Stepper(
                    "application.presentation.featuredLimit \(viewModel.featuredLimit)",
                    value: $viewModel.featuredLimit,
                    in: 1...PresentationSettings.maximumFeaturedLimit
                )
            }
        }
        .disabled(viewModel.isSaving)
    }
}

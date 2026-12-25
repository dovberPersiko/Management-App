import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// Whether the dedication is featured, and where it is shown.
struct DedicationDisplaySection: View {
    let viewModel: DedicationEditorViewModel

    var body: some View {
        @Bindable var viewModel = viewModel

        Section("dedication.display") {
            Toggle("dedications.featured", isOn: $viewModel.form.isFeatured)
            Toggle("dedication.placement.list", isOn: shows(.dedicationsScreen))
            Toggle("dedication.placement.splash", isOn: shows(.splash))
        }
    }

    private func shows(_ placement: DedicationPlacement) -> Binding<Bool> {
        Binding {
            viewModel.form.placements.contains(placement)
        } set: { isShown in
            if isShown {
                viewModel.form.placements.insert(placement)
            } else {
                viewModel.form.placements.remove(placement)
            }
        }
    }
}

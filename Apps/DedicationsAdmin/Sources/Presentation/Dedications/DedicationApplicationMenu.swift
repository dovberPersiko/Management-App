import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// Chooses the application whose dedications are listed.
struct DedicationApplicationMenu: View {
    let viewModel: DedicationsViewModel

    var body: some View {
        Menu {
            Picker("dedications.application", selection: selection) {
                ForEach(viewModel.applications) { application in
                    Text(application.name)
                        .tag(Optional(application.id))
                }
            }
        } label: {
            Label(
                viewModel.selectedApplication?.name ?? "",
                systemImage: "square.grid.2x2"
            )
            .labelStyle(.titleAndIcon)
        }
        .accessibilityIdentifier("dedications-application")
    }

    private var selection: Binding<ApplicationID?> {
        Binding {
            viewModel.selectedApplicationID
        } set: { id in
            if let id {
                Task {
                    await viewModel.select(applicationID: id)
                }
            }
        }
    }
}

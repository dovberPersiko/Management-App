import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationFilterMenu: View {
    let viewModel: DedicationsViewModel

    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var viewModel = viewModel

        Menu {
            Picker("dedications.filter.type", selection: $viewModel.typeFilter) {
                Text("dedications.filter.all").tag(DedicationTypeID?.none)
                ForEach(viewModel.types) { type in
                    Text(type.title(for: locale)).tag(Optional(type.id))
                }
            }
            .pickerStyle(.menu)

            Picker("dedications.filter.status", selection: $viewModel.statusFilter) {
                Text("dedications.filter.all").tag(PublicationStatus?.none)
                ForEach(PublicationStatus.allCases, id: \.self) { status in
                    Text(status.title).tag(Optional(status))
                }
            }
            .pickerStyle(.menu)

            Picker("dedications.filter.prominence", selection: $viewModel.prominenceFilter) {
                Text("dedications.filter.all").tag(DedicationProminence?.none)
                Text("dedications.featured").tag(Optional(DedicationProminence.featured))
                Text("dedications.regular").tag(Optional(DedicationProminence.regular))
            }
            .pickerStyle(.menu)

            Button("dedications.filter.clear", action: viewModel.clearFilters)
                .disabled(!viewModel.isFiltering)
        } label: {
            Label(
                "dedications.filter",
                systemImage: viewModel.isFiltering
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
    }
}

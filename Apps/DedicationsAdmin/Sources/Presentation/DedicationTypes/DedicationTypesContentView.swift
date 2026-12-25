import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTypesContentView: View {
    let viewModel: DedicationTypesViewModel
    let edit: (DedicationType) -> Void

    @State private var typeToDelete: DedicationType?

    var body: some View {
        switch viewModel.state {
        case .loading:
            AdminLoadingStateView(title: "types.loading")
        case .empty:
            AdminEmptyStateView(
                title: "types.empty.title",
                systemImage: "tag",
                description: "types.empty.description",
                actionTitle: "types.addDefaults",
                action: addDefaults
            )
        case let .content(types):
            list(types)
        case .offline:
            AdminOfflineStateView(retry: retry)
        case let .failure(message):
            AdminErrorStateView(message: message, retry: retry)
        }
    }

    private func list(_ types: [DedicationType]) -> some View {
        List {
            if let errorMessage = viewModel.actionErrorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }

            Section {
                ForEach(types) { type in
                    Button {
                        edit(type)
                    } label: {
                        DedicationTypeRowView(
                            type: type,
                            referenceCount: viewModel.referenceCounts[type.id]
                        )
                    }
                    .foregroundStyle(.primary)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("types.delete", systemImage: "trash") {
                            typeToDelete = type
                        }
                        .tint(.red)
                        Button(
                            type.isActive ? "types.archive" : "types.restore",
                            systemImage: type.isActive ? "archivebox" : "arrow.uturn.backward"
                        ) {
                            toggleArchived(type.id)
                        }
                        .tint(.orange)
                    }
                }
                .onMove(perform: move)
            }

            if !viewModel.missingDefaults.isEmpty {
                Section {
                    Button("types.addDefaults", systemImage: "plus.square.on.square") {
                        addDefaults()
                    }
                    .disabled(viewModel.isWorking)
                }
            }
        }
        .refreshable {
            await viewModel.load()
        }
        .confirmationDialog(
            "types.delete.confirmTitle",
            isPresented: isConfirmingDeletion,
            titleVisibility: .visible,
            presenting: typeToDelete
        ) { type in
            Button("types.delete.confirm", role: .destructive) {
                delete(type.id)
            }
        } message: { _ in
            Text("application.delete.confirmMessage")
        }
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding {
            typeToDelete != nil
        } set: { isPresented in
            if !isPresented {
                typeToDelete = nil
            }
        }
    }

    private func retry() {
        Task {
            await viewModel.load()
        }
    }

    private func addDefaults() {
        Task {
            await viewModel.addDefaultTypes()
        }
    }

    private func toggleArchived(_ id: DedicationTypeID) {
        Task {
            await viewModel.toggleArchived(id: id)
        }
    }

    private func delete(_ id: DedicationTypeID) {
        Task {
            await viewModel.delete(id: id)
        }
    }

    private func move(from offsets: IndexSet, to destination: Int) {
        Task {
            await viewModel.move(fromOffsets: offsets, toOffset: destination)
        }
    }
}

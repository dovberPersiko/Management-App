import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationsListView: View {
    let viewModel: DedicationsViewModel
    let copy: (DedicationRecord) -> Void
    let edit: (DedicationRecord) -> Void

    @State private var recordToDelete: DedicationRecord?

    var body: some View {
        List {
            if let errorMessage = viewModel.actionErrorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }

            Section {
                if viewModel.visibleRecords.isEmpty {
                    if viewModel.isFiltering {
                        Text("dedications.noMatches")
                        Button("dedications.filter.clear", action: viewModel.clearFilters)
                    } else {
                        Text("dedications.empty")
                    }
                }
                ForEach(viewModel.visibleRecords) { record in
                    row(record)
                        .moveDisabled(viewModel.isFiltering)
                }
                .onMove(perform: move)
            }

            if !viewModel.deletedRecords.isEmpty {
                Section {
                    NavigationLink(value: AdminRoute.dedicationTrash) {
                        Label {
                            Text("dedications.trash \(viewModel.deletedRecords.count)")
                        } icon: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
        }
        .refreshable {
            await viewModel.load()
        }
        .confirmationDialog(
            "dedications.delete.confirmTitle",
            isPresented: isConfirmingDeletion,
            titleVisibility: .visible,
            presenting: recordToDelete
        ) { record in
            Button("dedications.delete.confirm", role: .destructive) {
                delete(record)
            }
        } message: { _ in
            Text("dedications.delete.message")
        }
    }

    private func row(_ record: DedicationRecord) -> some View {
        Button {
            edit(record)
        } label: {
            DedicationRowView(
                record: record,
                language: viewModel.selectedApplication?.defaultLanguage,
                type: viewModel.types.first { $0.id == record.draft.typeId }
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("dedications.delete", systemImage: "trash") {
                recordToDelete = record
            }
            .tint(.red)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button("dedications.duplicate", systemImage: "plus.square.on.square") {
                duplicate(record)
            }
            if !viewModel.copyTargets.isEmpty {
                Button("dedications.copy", systemImage: "arrow.right.doc.on.clipboard") {
                    copy(record)
                }
                .tint(.blue)
            }
        }
        .contextMenu {
            Button("dedications.duplicate", systemImage: "plus.square.on.square") {
                duplicate(record)
            }
            if !viewModel.copyTargets.isEmpty {
                Button("dedications.copy", systemImage: "arrow.right.doc.on.clipboard") {
                    copy(record)
                }
            }
            Button("dedications.delete", systemImage: "trash", role: .destructive) {
                recordToDelete = record
            }
        }
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding {
            recordToDelete != nil
        } set: { isPresented in
            if !isPresented {
                recordToDelete = nil
            }
        }
    }

    private func duplicate(_ record: DedicationRecord) {
        Task {
            await viewModel.duplicate(record)
        }
    }

    private func delete(_ record: DedicationRecord) {
        Task {
            await viewModel.delete(record)
        }
    }

    private func move(from offsets: IndexSet, to destination: Int) {
        Task {
            await viewModel.move(fromOffsets: offsets, toOffset: destination)
        }
    }
}

import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTrashView: View {
    let viewModel: DedicationsViewModel

    @State private var recordToRemove: DedicationRecord?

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
                if viewModel.deletedRecords.isEmpty {
                    Text("dedications.trash.empty")
                }
                ForEach(viewModel.deletedRecords) { record in
                    DedicationTrashRowView(
                        record: record,
                        language: viewModel.selectedApplication?.defaultLanguage,
                        isDisabled: viewModel.isWorking,
                        restore: { restore(record) },
                        remove: { recordToRemove = record }
                    )
                }
            } footer: {
                Text("dedications.trash.footer")
            }
        }
        .onAppear(perform: viewModel.clearActionError)
        .navigationTitle("dedications.trash.title")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "dedications.remove.confirmTitle",
            isPresented: isConfirmingRemoval,
            titleVisibility: .visible,
            presenting: recordToRemove
        ) { record in
            Button("dedications.remove", role: .destructive) {
                remove(record)
            }
        } message: { _ in
            Text("application.delete.confirmMessage")
        }
    }

    private var isConfirmingRemoval: Binding<Bool> {
        Binding {
            recordToRemove != nil
        } set: { isPresented in
            if !isPresented {
                recordToRemove = nil
            }
        }
    }

    private func restore(_ record: DedicationRecord) {
        Task {
            await viewModel.restore(record)
        }
    }

    private func remove(_ record: DedicationRecord) {
        Task {
            await viewModel.deletePermanently(record)
        }
    }
}

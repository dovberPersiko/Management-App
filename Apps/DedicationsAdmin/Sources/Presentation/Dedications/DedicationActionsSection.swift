import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// Publishing, withdrawing, archiving and deleting.
struct DedicationActionsSection: View {
    let viewModel: DedicationEditorViewModel
    let close: @MainActor () -> Void

    @State private var isConfirmingDeletion = false

    var body: some View {
        Section {
            if let status = viewModel.record?.status {
                LabeledContent("dedication.status") {
                    Text(status.title)
                }
            }
            if viewModel.record?.status != .archived {
                Button(
                    viewModel.record?.status == .published
                        ? "dedication.publishChanges" : "dedication.publish",
                    systemImage: "paperplane",
                    action: publish
                )
                .disabled(!viewModel.canPublish)
            }
            if viewModel.record?.status == .published {
                Button("dedication.unpublish", systemImage: "eye.slash", action: unpublish)
            }
            if let status = viewModel.record?.status, status.canTransition(to: .archived) {
                Button("dedication.archive", systemImage: "archivebox", action: archive)
            }
            if viewModel.record?.status == .archived {
                Button("dedication.unarchive", systemImage: "arrow.uturn.backward") {
                    unarchive()
                }
            }
            if viewModel.record != nil {
                Button("dedications.delete", systemImage: "trash", role: .destructive) {
                    isConfirmingDeletion = true
                }
                .confirmationDialog(
                    "dedications.delete.confirmTitle",
                    isPresented: $isConfirmingDeletion,
                    titleVisibility: .visible
                ) {
                    Button("dedications.delete.confirm", role: .destructive, action: delete)
                } message: {
                    Text("dedications.delete.message")
                }
            }
        }
    }

    private func publish() {
        Task {
            if await viewModel.publish() {
                close()
            }
        }
    }

    private func unpublish() {
        Task {
            _ = await viewModel.unpublish()
        }
    }

    private func archive() {
        Task {
            _ = await viewModel.archive()
        }
    }

    private func unarchive() {
        Task {
            _ = await viewModel.unarchive()
        }
    }

    private func delete() {
        Task {
            if await viewModel.delete() {
                close()
            }
        }
    }
}

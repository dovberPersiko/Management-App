import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// Copies a dedication into another application, after showing what the copy will lack.
struct DedicationCopyView: View {
    let viewModel: DedicationsViewModel
    let record: DedicationRecord

    @State private var targetID: ApplicationID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        Form {
            Section {
                Picker("dedications.copy.target", selection: $targetID) {
                    ForEach(viewModel.copyTargets) { application in
                        Text(application.name).tag(Optional(application.id))
                    }
                }
                .pickerStyle(.inline)
            }

            if let plan {
                Section {
                    if !plan.canCopy {
                        Text("dedications.error.noSharedLanguage")
                            .foregroundStyle(.red)
                    } else if plan.missingLanguages.isEmpty {
                        Text("dedications.copy.complete")
                    } else {
                        Text("dedications.copy.missing \(names(plan.missingLanguages))")
                        if plan.lacksDefaultLanguage {
                            Text("dedications.copy.needsDefault")
                        }
                    }
                    if plan.canCopy, !plan.droppedLanguages.isEmpty {
                        Text("dedications.copy.dropped \(names(plan.droppedLanguages))")
                    }
                }
            }

            if let errorMessage = viewModel.actionErrorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }
        }
        .navigationTitle("dedications.copy.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.cancel", action: dismiss.callAsFunction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("dedications.copy.confirm", action: copy)
                    .disabled(plan?.canCopy != true || viewModel.isWorking)
            }
        }
        .onAppear {
            viewModel.clearActionError()
            targetID = targetID ?? viewModel.copyTargets.first?.id
        }
    }

    private var plan: DedicationCopyPlan? {
        viewModel.copyTargets
            .first { $0.id == targetID }
            .map { DedicationCopyPlan(content: record.draft, target: $0) }
    }

    private func names(_ languages: [LanguageIdentifier]) -> String {
        languages
            .map { locale.localizedString(forIdentifier: $0.value) ?? $0.value }
            .formatted(.list(type: .and).locale(locale))
    }

    private func copy() {
        guard let targetID else {
            return
        }
        Task {
            if await viewModel.copy(record, to: targetID) {
                dismiss()
            }
        }
    }
}

import DedicationsDomain

/// The type being edited in the sheet, or a new one.
struct DedicationTypeEditorDestination: Identifiable {
    let type: DedicationType?

    var id: String {
        type?.id.value ?? "new"
    }
}

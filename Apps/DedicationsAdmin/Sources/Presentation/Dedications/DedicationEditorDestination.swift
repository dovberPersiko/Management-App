import DedicationsDomain

/// The dedication being edited in the sheet, or a new one.
struct DedicationEditorDestination: Identifiable {
    let application: Application
    let record: DedicationRecord?

    var id: String {
        record?.id.value ?? "new"
    }
}

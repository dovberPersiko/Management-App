import DedicationsDomain

struct ApplicationEditorDestination: Identifiable {
    let application: Application?

    var id: String {
        application?.id.value ?? "new-application"
    }
}

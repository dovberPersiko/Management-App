import DedicationsDomain

struct DedicationStorageKey: Hashable, Sendable {
    let applicationId: ApplicationID
    let dedicationId: DedicationID

    var repositoryIdentifier: String {
        "\(applicationId.value)/\(dedicationId.value)"
    }
}

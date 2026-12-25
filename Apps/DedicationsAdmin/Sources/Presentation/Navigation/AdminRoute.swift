import DedicationsDomain

enum AdminRoute: Hashable {
    case applicationDetails(ApplicationID)
    case dedicationEditor(ApplicationID)
    case dedicationTrash
}

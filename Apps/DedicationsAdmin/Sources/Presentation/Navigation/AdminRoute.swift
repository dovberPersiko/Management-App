import DedicationsDomain

enum AdminRoute: Hashable {
    case newApplication
    case applicationDetails(ApplicationID)
    case dedicationEditor(ApplicationID)
}

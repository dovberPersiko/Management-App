import DedicationsDomain
import SwiftUI

extension PublicationStatus {
    var title: LocalizedStringKey {
        switch self {
        case .draft: "dedications.status.draft"
        case .published: "dedications.status.published"
        case .unpublished: "dedications.status.unpublished"
        case .archived: "dedications.status.archived"
        }
    }
}

import DedicationsDomain
import Foundation

/// The fields of the public documents, as Docs/FIRESTORE_SCHEMA.md lists them.
enum PublicDocumentFields {
    /// The only version of the public documents this Kit reads.
    static let schemaVersion = 2

    /// What every version of a document has.
    struct Version: Decodable {
        let schemaVersion: Int
    }

    struct Application: Decodable {
        let schemaVersion: Int
        let supportedLanguages: [LanguageIdentifier]
        let defaultLanguage: LanguageIdentifier
        let presentation: PresentationSettings
        let revision: String
    }

    struct Catalog: Decodable {
        let schemaVersion: Int
        let revision: String
    }

    struct DedicationType: Decodable {
        let schemaVersion: Int
        let localizedTitles: [String: String]
        let sortOrder: Int
    }

    struct Dedication: Decodable {
        struct Translation: Decodable {
            let title: String
            let name: String
            let description: String?
        }

        let schemaVersion: Int
        let typeId: DedicationTypeID
        let translations: [String: Translation]
        let isFeatured: Bool
        let placements: [String]
        let startDate: Date?
        let endDate: Date?
        let sortOrder: Int
        let publishedAt: Date
    }
}

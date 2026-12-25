import DedicationsDomain
import Foundation

enum KitFixtures {
    static func application(revision: String) throws -> PublishedApplication {
        let hebrew = try LanguageIdentifier("he")
        return PublishedApplication(
            supportedLanguages: [hebrew],
            defaultLanguage: hebrew,
            presentation: .standard,
            revision: revision
        )
    }

    static func type(title: String) throws -> PublishedType {
        PublishedType(
            id: try DedicationTypeID("memorial"),
            localizedTitles: [try LanguageIdentifier("he"): title],
            sortOrder: 0
        )
    }

    static func dedication(_ id: String) throws -> PublishedDedication {
        try PublishedDedication(
            id: DedicationID(id),
            applicationId: ApplicationID("app"),
            typeId: DedicationTypeID("memorial"),
            typeTitles: [:],
            translations: [
                LanguageIdentifier("he"): DedicationTranslation(title: "כותרת", name: "שם")
            ],
            isFeatured: false,
            placements: [.dedicationsScreen],
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: nil,
            sortOrder: 0,
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000.5)
        )
    }
}

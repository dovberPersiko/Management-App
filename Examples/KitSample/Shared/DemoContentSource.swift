import DedicationsDomain
import DedicationsKit
import Foundation

/// Made-up content, so that the samples run without a server. A real app uses
/// `DedicationsClient(configuration:)` instead.
struct DemoContentSource: PublishedContentSource {
    func application(_ id: ApplicationID) throws -> PublishedApplication? {
        PublishedApplication(
            supportedLanguages: [try LanguageIdentifier("he"), try LanguageIdentifier("en")],
            defaultLanguage: try LanguageIdentifier("he"),
            presentation: .standard,
            revision: "1"
        )
    }

    func catalogRevision() -> String {
        "1"
    }

    func types() throws -> [PublishedType] {
        [
            PublishedType(
                id: try DedicationTypeID("memorial"),
                localizedTitles: [
                    try LanguageIdentifier("he"): "לעילוי נשמת",
                    try LanguageIdentifier("en"): "In memory",
                ],
                sortOrder: 0
            )
        ]
    }

    func dedications(of id: ApplicationID) throws -> [PublishedDedication] {
        try [
            dedication(
                "first", of: id, order: 0, isFeatured: true,
                hebrew: ("לזכר יקירנו", "ישראל ישראלי", "תהא נשמתו צרורה בצרור החיים"),
                english: ("In loving memory of", "Israel Israeli", "May his memory be a blessing")),
            dedication(
                "second", of: id, order: 1, isFeatured: false,
                hebrew: ("לעילוי נשמת", "שרה כהן", nil),
                english: ("Remembering", "Sarah Cohen", nil)),
        ]
    }

    private func dedication(
        _ name: String,
        of applicationID: ApplicationID,
        order: Int,
        isFeatured: Bool,
        hebrew: (String, String, String?),
        english: (String, String, String?)
    ) throws -> PublishedDedication {
        try PublishedDedication(
            id: DedicationID(name),
            applicationId: applicationID,
            typeId: DedicationTypeID("memorial"),
            typeTitles: [:],
            translations: [
                LanguageIdentifier("he"): DedicationTranslation(
                    title: hebrew.0, name: hebrew.1, description: hebrew.2),
                LanguageIdentifier("en"): DedicationTranslation(
                    title: english.0, name: english.1, description: english.2),
            ],
            isFeatured: isFeatured,
            placements: [.dedicationsScreen],
            startDate: nil,
            endDate: nil,
            sortOrder: order,
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

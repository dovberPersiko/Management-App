import DedicationsDomain
import Foundation

/// Factory for the required initial configurable dedication types.
public enum InitialDedicationTypes {
    /// Creates memorial, recovery, success, and merit documents in English and Hebrew.
    public static func documents(
        createdAt: Date,
        updatedAt: Date
    ) throws -> [DedicationTypeID: DedicationTypeDocument] {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        let definitions = [
            ("memorial", "Memorial", "לעילוי נשמת", 0),
            ("recovery", "Recovery", "לרפואה שלמה", 1),
            ("success", "Success", "להצלחה", 2),
            ("merit", "Merit", "לזכות", 3),
        ]

        var documents: [DedicationTypeID: DedicationTypeDocument] = [:]
        for (rawID, englishTitle, hebrewTitle, sortOrder) in definitions {
            let id = try DedicationTypeID(rawID)
            let type = try DedicationType(
                id: id,
                localizedTitles: [english: englishTitle, hebrew: hebrewTitle],
                sortOrder: sortOrder,
                isActive: true
            )
            documents[id] = DedicationTypeDocument(
                dedicationType: type,
                createdAt: createdAt,
                updatedAt: updatedAt
            )
        }
        return documents
    }
}

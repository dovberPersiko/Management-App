extension DedicationType {
    /// The types offered to a new installation, in display order. They are stored like any other
    /// type, so an administrator can rename, reorder or archive them.
    public static func defaults() throws -> [DedicationType] {
        let titles: [(id: String, english: String, hebrew: String)] = [
            ("memorial", "In memory of", "לעילוי נשמת"),
            ("recovery", "For recovery", "לרפואה שלמה"),
            ("success", "For success", "להצלחת"),
            ("blessing", "For blessings", "לברכה"),
            ("merit", "In merit of", "לזכות"),
        ]
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        return try titles.enumerated().map { index, title in
            try DedicationType(
                id: DedicationTypeID(title.id),
                localizedTitles: [english: title.english, hebrew: title.hebrew],
                sortOrder: index * DisplayOrder.spacing,
                isActive: true
            )
        }
    }
}

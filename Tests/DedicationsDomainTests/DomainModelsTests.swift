import Foundation
import Testing

@testable import DedicationsDomain

@Test
func applicationSummaryRejectsNegativeCounts() throws {
    let application = try makeApplication()

    #expect(
        throws: DomainValidationError.negativeCount(
            field: "application.activeDedicationCount",
            value: -1
        )
    ) {
        try ApplicationSummary(
            application: application,
            activeDedicationCount: -1,
            featuredDedicationCount: 0
        )
    }
}

@Test
func languageIdentifiersNormalizeBCP47Tags() throws {
    #expect(try LanguageIdentifier("EN-us").value == "en-US")
    #expect(try LanguageIdentifier("zh-hant-tw").value == "zh-Hant-TW")
    #expect(try LanguageIdentifier("x-INTERNAL").value == "x-internal")
}

@Test
func malformedLanguageIdentifierIsRejected() {
    #expect(throws: DomainValidationError.invalidLanguageIdentifier("en_US")) {
        try LanguageIdentifier("en_US")
    }
}

@Test
func languageIdentifiersRespectFirestoreLengthLimit() {
    let oversizedTag = "x-abcdefgh-abcdefgh-abcdefgh-abcdefgh"

    #expect(oversizedTag.count > LanguageIdentifier.maximumLength)
    #expect(throws: DomainValidationError.invalidLanguageIdentifier(oversizedTag)) {
        try LanguageIdentifier(oversizedTag)
    }
}

@Test
func stableIdentifiersMatchFirestorePathContract() throws {
    let invalidIdentifiers = [
        "_reserved",
        "-prefixed",
        ".prefixed",
        String(repeating: "a", count: 129),
    ]

    for value in invalidIdentifiers {
        #expect(
            throws: DomainValidationError.invalidIdentifier(field: "applicationId", value: value)
        ) {
            try ApplicationID(value)
        }
    }

    let maximumLengthIdentifier = String(repeating: "a", count: 128)
    #expect(try ApplicationID(maximumLengthIdentifier).value == maximumLengthIdentifier)
}

@Test
func applicationRejectsMoreThanFiveSupportedLanguages() throws {
    let languages = try ["en", "he", "fr", "de", "es", "it"].map(LanguageIdentifier.init)

    #expect(
        throws: DomainValidationError.tooManyLanguages(
            field: "application.supportedLanguages",
            maximum: 5,
            actual: 6
        )
    ) {
        try makeApplication(
            supportedLanguages: languages,
            defaultLanguage: languages[0]
        )
    }
}

@Test
func applicationTextMatchesFirestoreLimits() throws {
    let maximumName = String(repeating: "a", count: Application.maximumNameLength)
    let maximumBundleIdentifier =
        "a." + String(repeating: "b", count: Application.maximumBundleIdentifierLength - 2)

    #expect(
        try makeApplication(
            name: maximumName,
            bundleIdentifier: maximumBundleIdentifier
        ).name == maximumName
    )

    let oversizedName = maximumName + "a"
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "application.name",
            maximum: Application.maximumNameLength,
            actual: oversizedName.count
        )
    ) {
        try makeApplication(name: oversizedName)
    }

    let oversizedBundleIdentifier = maximumBundleIdentifier + "b"
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "application.bundleIdentifier",
            maximum: Application.maximumBundleIdentifierLength,
            actual: oversizedBundleIdentifier.count
        )
    ) {
        try makeApplication(bundleIdentifier: oversizedBundleIdentifier)
    }
}

@Test
func dedicationRejectsMoreThanFiveTranslations() throws {
    let languages = try ["en", "he", "fr", "de", "es", "it"].map(LanguageIdentifier.init)
    let translations = try Dictionary(
        uniqueKeysWithValues: languages.map { ($0, try makeTranslation()) }
    )

    #expect(
        throws: DomainValidationError.tooManyLanguages(
            field: "dedication.translations",
            maximum: 5,
            actual: 6
        )
    ) {
        try makeDedication(translations: translations)
    }
}

@Test
func applicationRequiresDefaultLanguageAmongSupportedLanguages() throws {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")

    #expect(throws: DomainValidationError.defaultLanguageNotSupported(hebrew)) {
        try Application(
            id: ApplicationID("application-one"),
            name: "Application One",
            bundleIdentifier: "com.example.application-one",
            supportedLanguages: [english],
            defaultLanguage: hebrew,
            isActive: true,
            createdAt: referenceDate,
            updatedAt: referenceDate
        )
    }
}

@Test
func dedicationRejectsInvalidDateRange() throws {
    let startDate = referenceDate.addingTimeInterval(60)
    let endDate = referenceDate

    #expect(
        throws: DomainValidationError.invalidSchedule(
            startDate: startDate,
            endDate: endDate
        )
    ) {
        try makeDedication(startDate: startDate, endDate: endDate)
    }
}

@Test
func dedicationRequiresAtLeastOnePlacement() throws {
    #expect(throws: DomainValidationError.placementsEmpty) {
        try makeDedication(placements: [])
    }
}

@Test
func dedicationRequiresAtLeastOneTranslation() throws {
    #expect(throws: DomainValidationError.translationsEmpty) {
        try makeDedication(translations: [:])
    }
}

@Test
func translationRejectsBlankRequiredText() {
    #expect(throws: DomainValidationError.emptyValue(field: "translation.title")) {
        try DedicationTranslation(title: "  ", name: "Example Person")
    }
}

@Test
func dedicationTranslationTextMatchesFirestoreLimits() throws {
    let maximumTitle = String(
        repeating: "t",
        count: DedicationTranslation.maximumTitleLength
    )
    let maximumName = String(
        repeating: "n",
        count: DedicationTranslation.maximumNameLength
    )
    let maximumDescription = String(
        repeating: "d",
        count: DedicationTranslation.maximumDescriptionLength
    )

    let translation = try DedicationTranslation(
        title: maximumTitle,
        name: maximumName,
        description: maximumDescription
    )
    #expect(translation.title == maximumTitle)

    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "translation.title",
            maximum: DedicationTranslation.maximumTitleLength,
            actual: maximumTitle.count + 1
        )
    ) {
        try DedicationTranslation(title: maximumTitle + "t", name: maximumName)
    }
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "translation.name",
            maximum: DedicationTranslation.maximumNameLength,
            actual: maximumName.count + 1
        )
    ) {
        try DedicationTranslation(title: maximumTitle, name: maximumName + "n")
    }
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "translation.description",
            maximum: DedicationTranslation.maximumDescriptionLength,
            actual: maximumDescription.count + 1
        )
    ) {
        try DedicationTranslation(
            title: maximumTitle,
            name: maximumName,
            description: maximumDescription + "d"
        )
    }
}

@Test
func applicationRejectsBackdatedUpdates() throws {
    let english = try LanguageIdentifier("en")
    let updatedAt = referenceDate.addingTimeInterval(-1)

    #expect(
        throws: DomainValidationError.invalidAuditDates(
            createdAt: referenceDate,
            updatedAt: updatedAt
        )
    ) {
        try Application(
            id: ApplicationID("application-one"),
            name: "Application One",
            bundleIdentifier: "com.example.application-one",
            supportedLanguages: [english],
            defaultLanguage: english,
            isActive: true,
            createdAt: referenceDate,
            updatedAt: updatedAt
        )
    }
}

@Test
func onlyTheDefaultLanguageIsRequiredAndMissingLanguagesAreReported() throws {
    let english = try LanguageIdentifier("en-US")
    let hebrew = try LanguageIdentifier("he-IL")
    let application = try makeApplication(
        supportedLanguages: [english, hebrew],
        defaultLanguage: english
    )
    let dedication = try makeDedication(
        translations: [english: try makeTranslation()]
    )

    try application.validate(dedication: dedication)
    #expect(application.missingLanguages(in: dedication.translations) == [hebrew])
}

@Test
func dedicationWithoutDefaultLanguageTextIsRejected() throws {
    let english = try LanguageIdentifier("en-US")
    let hebrew = try LanguageIdentifier("he-IL")
    let application = try makeApplication(
        supportedLanguages: [english, hebrew],
        defaultLanguage: hebrew
    )
    let dedication = try makeDedication(translations: [english: try makeTranslation()])

    #expect(throws: DomainValidationError.missingTranslations([hebrew])) {
        try application.validate(dedication: dedication)
    }
}

@Test
func dedicationTypeRemainsDynamic() throws {
    let english = try LanguageIdentifier("en")
    let type = try DedicationType(
        id: DedicationTypeID("community-anniversary"),
        localizedTitles: [english: "Community anniversary"],
        sortOrder: 4,
        isActive: true
    )

    #expect(type.id.value == "community-anniversary")
}

@Test
func dedicationTypeTitlesMatchFirestoreLimit() throws {
    let english = try LanguageIdentifier("en")
    let maximumTitle = String(
        repeating: "t",
        count: DedicationType.maximumLocalizedTitleLength
    )

    let type = try DedicationType(
        id: DedicationTypeID("maximum-title"),
        localizedTitles: [english: maximumTitle],
        sortOrder: 0,
        isActive: true
    )
    #expect(type.localizedTitles[english] == maximumTitle)

    let oversizedTitle = maximumTitle + "t"
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "dedicationType.localizedTitle",
            maximum: DedicationType.maximumLocalizedTitleLength,
            actual: oversizedTitle.count
        )
    ) {
        try DedicationType(
            id: DedicationTypeID("oversized-title"),
            localizedTitles: [english: oversizedTitle],
            sortOrder: 0,
            isActive: true
        )
    }

    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "publishedDedication.typeTitle",
            maximum: DedicationType.maximumLocalizedTitleLength,
            actual: oversizedTitle.count
        )
    ) {
        try PublishedDedication(
            id: DedicationID("published-dedication"),
            applicationId: ApplicationID("application-one"),
            typeId: DedicationTypeID("oversized-title"),
            typeTitles: [english: oversizedTitle],
            translations: [english: try makeTranslation()],
            isFeatured: false,
            placements: [.dedicationsScreen],
            startDate: nil,
            endDate: nil,
            sortOrder: 0,
            publishedAt: referenceDate
        )
    }
}

@Test
func multipleDedicationsCanBeFeatured() throws {
    let first = try makeDedication(id: DedicationID("first"), isFeatured: true)
    let second = try makeDedication(id: DedicationID("second"), isFeatured: true)

    #expect(first.isFeatured)
    #expect(second.isFeatured)
}

@Test
func allModelsRoundTripThroughCodable() throws {
    let english = try LanguageIdentifier("en-US")
    let hebrew = try LanguageIdentifier("he-IL")
    let translation = try makeTranslation()
    let application = try makeApplication(
        supportedLanguages: [english, hebrew],
        defaultLanguage: english
    )
    let dedication = try makeDedication(
        translations: [
            english: translation,
            hebrew: try DedicationTranslation(title: "לזכר", name: "ישראל"),
        ]
    )
    let dedicationType = try DedicationType(
        id: DedicationTypeID("memorial"),
        localizedTitles: [english: "Memorial", hebrew: "לעילוי נשמת"],
        sortOrder: 0,
        isActive: true
    )
    let publishedDedication = try PublishedDedication(
        id: dedication.id,
        applicationId: dedication.applicationId,
        typeId: dedication.typeId,
        typeTitles: dedicationType.localizedTitles,
        translations: dedication.translations,
        isFeatured: dedication.isFeatured,
        placements: dedication.placements,
        startDate: dedication.startDate,
        endDate: dedication.endDate,
        sortOrder: dedication.sortOrder,
        publishedAt: referenceDate
    )

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let decoder = JSONDecoder()

    #expect(try roundTrip(application, encoder: encoder, decoder: decoder) == application)
    #expect(try roundTrip(dedication, encoder: encoder, decoder: decoder) == dedication)
    #expect(try roundTrip(translation, encoder: encoder, decoder: decoder) == translation)
    #expect(try roundTrip(dedicationType, encoder: encoder, decoder: decoder) == dedicationType)
    #expect(
        try roundTrip(publishedDedication, encoder: encoder, decoder: decoder)
            == publishedDedication
    )

    let dedicationData = try encoder.encode(dedication)
    let object = try #require(JSONSerialization.jsonObject(with: dedicationData) as? [String: Any])
    let translations = try #require(object["translations"] as? [String: Any])
    #expect(translations["en-US"] != nil)
    #expect(translations["he-IL"] != nil)
}

@Test
func decodingRevalidatesApplicationSettings() throws {
    let application = try makeApplication()
    let encoded = try JSONEncoder().encode(application)
    var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    object["defaultLanguage"] = "fr"
    let invalidData = try JSONSerialization.data(withJSONObject: object)
    let french = try LanguageIdentifier("fr")

    #expect(throws: DomainValidationError.defaultLanguageNotSupported(french)) {
        try JSONDecoder().decode(Application.self, from: invalidData)
    }
}

@Test
func decodingRejectsInvalidDedicationDateRange() throws {
    let startDate = referenceDate
    let dedication = try makeDedication(
        startDate: startDate,
        endDate: startDate.addingTimeInterval(60)
    )
    let encoded = try JSONEncoder().encode(dedication)
    var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    object["endDate"] = object["startDate"]
    let invalidData = try JSONSerialization.data(withJSONObject: object)

    #expect(
        throws: DomainValidationError.invalidSchedule(
            startDate: startDate,
            endDate: startDate
        )
    ) {
        try JSONDecoder().decode(Dedication.self, from: invalidData)
    }
}

private let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

private func makeApplication(
    name: String = "Application One",
    bundleIdentifier: String = "com.example.application-one",
    supportedLanguages: [LanguageIdentifier]? = nil,
    defaultLanguage: LanguageIdentifier? = nil
) throws -> Application {
    let english = try LanguageIdentifier("en-US")
    return try Application(
        id: ApplicationID("application-one"),
        name: name,
        bundleIdentifier: bundleIdentifier,
        supportedLanguages: supportedLanguages ?? [english],
        defaultLanguage: defaultLanguage ?? english,
        isActive: true,
        createdAt: referenceDate,
        updatedAt: referenceDate.addingTimeInterval(30)
    )
}

private func makeDedication(
    id: DedicationID? = nil,
    translations: [LanguageIdentifier: DedicationTranslation]? = nil,
    isFeatured: Bool = false,
    placements: Set<DedicationPlacement> = [.splash, .dedicationsScreen],
    startDate: Date? = nil,
    endDate: Date? = nil
) throws -> Dedication {
    let english = try LanguageIdentifier("en-US")
    return try Dedication(
        id: id ?? DedicationID("dedication-one"),
        applicationId: ApplicationID("application-one"),
        typeId: DedicationTypeID("memorial"),
        translations: translations ?? [english: try makeTranslation()],
        isFeatured: isFeatured,
        placements: placements,
        isActive: true,
        startDate: startDate,
        endDate: endDate,
        sortOrder: 0,
        createdAt: referenceDate,
        updatedAt: referenceDate.addingTimeInterval(30)
    )
}

private func makeTranslation() throws -> DedicationTranslation {
    try DedicationTranslation(
        title: "In memory of",
        name: "Example Person",
        description: "A lasting dedication"
    )
}

private func roundTrip<Value: Codable>(
    _ value: Value,
    encoder: JSONEncoder,
    decoder: JSONDecoder
) throws -> Value {
    try decoder.decode(Value.self, from: encoder.encode(value))
}

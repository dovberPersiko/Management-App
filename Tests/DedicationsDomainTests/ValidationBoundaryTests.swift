import Foundation
import Testing

@testable import DedicationsDomain

private let created = Date(timeIntervalSince1970: 1_700_000_000)

/// Shin with its dot and a qamats: one character on screen, three in Security Rules `size()`.
private let pointedShin = "\u{05E9}\u{05C1}\u{05B8}"

@Test
func textLimitsCountUTF16UnitsLikeSecurityRules() throws {
    let limit = DedicationTranslation.maximumNameLength
    let fits = String(repeating: pointedShin, count: limit / 3)
    let tooLong = fits + pointedShin

    #expect(try DedicationTranslation(title: "Title", name: fits).name == fits)
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "translation.name", maximum: limit, actual: limit / 3 * 3 + 3)
    ) {
        try DedicationTranslation(title: "Title", name: tooLong)
    }
}

@Test(arguments: [
    ("EN-us", "en-US"), ("zh-hant-tw", "zh-Hant-TW"), ("es-419", "es-419"),
    ("sl-rozaj-biske", "sl-rozaj-biske"), ("de-CH-1901", "de-CH-1901"),
    ("en-a-bbb-x-a-ccc", "en-a-bbb-x-a-ccc"), ("X-Private", "x-private"),
    ("I-KLINGON", "i-klingon"), ("zh-yue-HK", "zh-yue-HK"),
])
func languageTagsAreNormalized(input: String, expected: String) throws {
    #expect(try LanguageIdentifier(input).value == expected)
}

@Test(arguments: [
    "", "e", "en-", "en--US", "en_US", "123", "x", "x-", "en-x", "en-a", "en-a-bbb-a-ccc",
    "de-DE-1901-1901", "en-US-US-US", "en-abcdefghi",
])
func malformedLanguageTagsAreRejected(input: String) {
    #expect(throws: DomainValidationError.invalidLanguageIdentifier(input)) {
        try LanguageIdentifier(input)
    }
}

@Test
func dedicationTypesNeedBoundedTitlesAndANonnegativePosition() throws {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")
    let id = try DedicationTypeID("memorial")
    let limit = DedicationType.maximumLocalizedTitleLength

    #expect(throws: DomainValidationError.localizedTitlesEmpty) {
        try DedicationType(id: id, localizedTitles: [:], sortOrder: 0, isActive: true)
    }
    #expect(throws: DomainValidationError.negativeSortOrder(-1)) {
        try DedicationType(id: id, localizedTitles: [english: "A"], sortOrder: -1, isActive: true)
    }
    #expect(
        throws: DomainValidationError.valueTooLong(
            field: "dedicationType.localizedTitle", maximum: limit, actual: limit + 1)
    ) {
        try DedicationType(
            id: id, localizedTitles: [english: String(repeating: "a", count: limit + 1)],
            sortOrder: 0, isActive: true)
    }

    let type = try DedicationType(
        id: id, localizedTitles: [english: "Memorial"], sortOrder: 0, isActive: true)
    #expect(throws: DomainValidationError.missingTranslations([hebrew])) {
        try type.validateLocalizedTitles(requiredLanguages: [english, hebrew])
    }
}

@Test
func authenticationSessionsRejectBlankValues() throws {
    #expect(throws: DomainValidationError.emptyValue(field: "authenticationSession.id")) {
        try AuthenticationSession(id: " ", email: "a@example.com")
    }
    #expect(throws: DomainValidationError.emptyValue(field: "authenticationSession.email")) {
        try AuthenticationSession(id: "uid", email: "")
    }
    #expect(throws: DomainValidationError.emptyValue(field: "authenticationSession.displayName")) {
        try AuthenticationSession(id: "uid", email: "a@example.com", displayName: " ")
    }

    let session = try AuthenticationSession(id: "uid", email: "a@example.com")
    let data = try JSONEncoder().encode(session)
    #expect(try JSONDecoder().decode(AuthenticationSession.self, from: data) == session)
}

@Test
func administratorGrantsRoundTripThroughCodable() throws {
    let administrator = try Administrator(
        id: "uid", role: .administrator, isActive: false, createdAt: created, updatedAt: created)

    let data = try JSONEncoder().encode(administrator)

    #expect(try JSONDecoder().decode(Administrator.self, from: data) == administrator)
}

@Test
func presentationSettingsDefaultToShowingEverythingAndRevalidateOnDecoding() throws {
    #expect(PresentationSettings.standard.showsTypeTitle)
    #expect(PresentationSettings.standard.showsDescription)
    #expect(PresentationSettings.standard.featuredLimit == nil)

    let data = try JSONEncoder().encode(PresentationSettings.standard)
    #expect(try JSONDecoder().decode(PresentationSettings.self, from: data) == .standard)

    let invalid = Data(
        #"{"showsTypeTitle": true, "showsDescription": true, "featuredLimit": 0}"#.utf8)
    #expect(throws: DomainValidationError.invalidFeaturedLimit(0)) {
        try JSONDecoder().decode(PresentationSettings.self, from: invalid)
    }
}

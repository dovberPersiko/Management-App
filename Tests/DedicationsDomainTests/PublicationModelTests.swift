import Foundation
import Testing

@testable import DedicationsDomain

private let created = Date(timeIntervalSince1970: 1_700_000_000)
private let later = created.addingTimeInterval(3_600)

/// Every transition that is allowed; all other pairs must be refused.
private let allowedTransitions: [(PublicationStatus, PublicationStatus)] = [
    (.draft, .published), (.draft, .archived),
    (.published, .published), (.published, .unpublished), (.published, .archived),
    (.unpublished, .published), (.unpublished, .archived),
    (.archived, .draft),
]

@Test(arguments: PublicationStatus.allCases, PublicationStatus.allCases)
func statusTransitionsMatchTheTable(from: PublicationStatus, to: PublicationStatus) {
    let expected = allowedTransitions.contains { $0 == (from, to) }

    #expect(from.canTransition(to: to) == expected)
}

@Test
func scheduleIncludesItsStartAndExcludesItsEnd() throws {
    let schedule = try PublicationSchedule(startDate: created, endDate: later)

    #expect(schedule.window(at: created.addingTimeInterval(-1)) == .upcoming)
    #expect(schedule.window(at: created) == .current)
    #expect(schedule.window(at: later.addingTimeInterval(-1)) == .current)
    #expect(schedule.window(at: later) == .expired)
    #expect(PublicationSchedule.permanent.window(at: .distantFuture) == .current)
}

@Test(arguments: [0.0, -1.0])
func scheduleRejectsAnEndThatIsNotAfterItsStart(offset: Double) {
    let end = created.addingTimeInterval(offset)

    #expect(throws: DomainValidationError.invalidSchedule(startDate: created, endDate: end)) {
        try PublicationSchedule(startDate: created, endDate: end)
    }
}

@Test
func decodingRevalidatesASchedule() {
    let invalid = Data(#"{"startDate": 10, "endDate": 5}"#.utf8)

    #expect(throws: DomainValidationError.self) {
        try JSONDecoder().decode(PublicationSchedule.self, from: invalid)
    }
}

@Test
func contentNeedsTextAndAPlacement() throws {
    #expect(throws: DomainValidationError.translationsEmpty) {
        try makeContent(languages: [])
    }
    #expect(throws: DomainValidationError.placementsEmpty) {
        try makeContent(placements: [])
    }
}

@Test
func contentAcceptsFiveLanguagesAndRejectsSix() throws {
    let five = ["en", "he", "fr", "es", "ru"]

    #expect(try makeContent(languages: five).translations.count == 5)
    #expect(throws: DomainValidationError.self) {
        try makeContent(languages: five + ["de"])
    }
}

@Test
func publishingCopiesTheDraftAndRequiresTheDefaultLanguage() throws {
    let application = try makeApplication(defaultLanguage: "he")
    let englishOnly = try makeRecord(content: makeContent(languages: ["en"]))

    #expect(throws: DomainValidationError.missingTranslations([try LanguageIdentifier("he")])) {
        try englishOnly.publishing(in: application, at: later)
    }

    let published = try makeRecord().publishing(in: application, at: later)

    #expect(published.status == .published)
    #expect(published.publicContent == published.draft)
    #expect(published.updatedAt == later)
    #expect(published.hasUnpublishedChanges == false)
}

@Test
func editingADraftLeavesThePublicVersionAlone() throws {
    let published = try makeRecord().publishing(in: makeApplication(), at: later)

    let edited = try published.editingDraft(makeContent(name: "Edited"), at: later)

    #expect(edited.status == .published)
    #expect(edited.publicContent == published.publicContent)
    #expect(edited.hasUnpublishedChanges)
}

@Test
func recordsRefuseForbiddenTransitions() throws {
    let draft = try makeRecord()

    #expect(
        throws: DomainValidationError.forbiddenStatusTransition(from: .draft, to: .unpublished)
    ) {
        try draft.unpublishing(at: later)
    }
    #expect(throws: DomainValidationError.forbiddenStatusTransition(from: .draft, to: .draft)) {
        try draft.unarchiving(at: later)
    }
}

@Test
func archivingHidesContentAndReturnsThroughDraft() throws {
    let application = try makeApplication()
    let archived = try makeRecord().publishing(in: application, at: later).archiving(at: later)

    #expect(archived.publicContent == nil)
    #expect(
        throws: DomainValidationError.forbiddenStatusTransition(from: .archived, to: .published)
    ) {
        try archived.publishing(in: application, at: later)
    }

    let restored = try archived.unarchiving(at: later)

    #expect(restored.status == .draft)
    #expect(restored.publicContent == nil)
}

@Test
func deletedRecordsCannotChangeAndComeBackUnpublished() throws {
    let application = try makeApplication()
    let published = try makeRecord().publishing(in: application, at: later)

    let deleted = try published.deleting(at: later)

    #expect(deleted.publicContent == nil)
    #expect(throws: DomainValidationError.dedicationDeleted) {
        try deleted.publishing(in: application, at: later)
    }
    #expect(throws: DomainValidationError.dedicationDeleted) {
        try deleted.editingDraft(makeContent(), at: later)
    }
    #expect(throws: DomainValidationError.dedicationDeleted) {
        try deleted.deleting(at: later)
    }

    let restored = try deleted.restoringDeleted(at: later)

    #expect(restored.deletedAt == nil)
    #expect(restored.status == .unpublished)
    #expect(restored.publicContent == nil)
    #expect(throws: DomainValidationError.dedicationNotDeleted) {
        try restored.restoringDeleted(at: later)
    }
}

@Test
func reorderingKeepsThePublicContentAndRejectsNegativePositions() throws {
    let published = try makeRecord().publishing(in: makeApplication(), at: later)

    let moved = try published.reordering(to: 2_048, at: later)

    #expect(moved.sortOrder == 2_048)
    #expect(moved.publicContent == published.publicContent)
    #expect(throws: DomainValidationError.negativeSortOrder(-1)) {
        try published.reordering(to: -1, at: later)
    }
}

@Test
func anEarlierClockNeverMovesAnUpdateTimeBackwards() throws {
    let record = try makeRecord()

    let edited = try record.editingDraft(makeContent(), at: created.addingTimeInterval(-60))

    #expect(edited.updatedAt == created)
}

@Test(arguments: [PublicationStatus.published, .unpublished])
func aPublishedStateNeedsAPublishedVersion(status: PublicationStatus) {
    #expect(throws: DomainValidationError.publishedVersionMissing(status)) {
        try DedicationRecord(
            id: DedicationID("record"),
            applicationId: ApplicationID("application"),
            status: status,
            draft: makeContent(),
            published: nil,
            sortOrder: 0,
            deletedAt: nil,
            createdAt: created,
            updatedAt: created,
            revision: 0
        )
    }
}

@Test
func recordsRoundTripThroughCodable() throws {
    let record = try makeRecord()
        .publishing(in: makeApplication(), at: later)
        .deleting(at: later)

    let data = try JSONEncoder().encode(record)

    #expect(try JSONDecoder().decode(DedicationRecord.self, from: data) == record)
}

@Test
func administratorNeedsAnIdentifierAndOrderedDates() throws {
    #expect(throws: DomainValidationError.emptyValue(field: "administrator.id")) {
        try Administrator(
            id: " ", role: .administrator, isActive: true, createdAt: created, updatedAt: later)
    }
    #expect(throws: DomainValidationError.self) {
        try Administrator(
            id: "uid", role: .administrator, isActive: true, createdAt: later, updatedAt: created)
    }
}

@Test(arguments: [(1, true), (20, true), (0, false), (21, false)])
func featuredLimitHasBounds(limit: Int, isValid: Bool) throws {
    let make = {
        try PresentationSettings(
            showsTypeTitle: true, showsDescription: false, featuredLimit: limit)
    }

    if isValid {
        #expect(try make().featuredLimit == limit)
    } else {
        #expect(throws: DomainValidationError.invalidFeaturedLimit(limit)) { try make() }
    }
}

private func makeContent(
    languages: [String] = ["en", "he"],
    name: String = "Example Person",
    placements: Set<DedicationPlacement> = [.dedicationsScreen]
) throws -> DedicationContent {
    var translations: [LanguageIdentifier: DedicationTranslation] = [:]
    for language in languages {
        translations[try LanguageIdentifier(language)] = try DedicationTranslation(
            title: "In memory of", name: name)
    }
    return try DedicationContent(
        typeId: DedicationTypeID("memorial"),
        translations: translations,
        isFeatured: false,
        placements: placements,
        schedule: .permanent
    )
}

private func makeRecord(content: DedicationContent? = nil) throws -> DedicationRecord {
    try DedicationRecord(
        newDraft: content ?? makeContent(),
        id: DedicationID("record"),
        applicationId: ApplicationID("application"),
        sortOrder: 0,
        createdAt: created
    )
}

private func makeApplication(defaultLanguage: String = "en") throws -> Application {
    try Application(
        id: ApplicationID("application"),
        name: "Application",
        bundleIdentifier: "com.example.application",
        supportedLanguages: [LanguageIdentifier("en"), LanguageIdentifier("he")],
        defaultLanguage: LanguageIdentifier(defaultLanguage),
        isActive: true,
        createdAt: created,
        updatedAt: created
    )
}

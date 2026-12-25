import DedicationsDomain
import Foundation
import Testing

@testable import DedicationsData

@Test
func administrativeDocumentsRoundTripThroughDomainAndCodable() throws {
    let application = try makeDataTestApplication()
    let applicationDocument = AdministrativeApplicationDocument(
        application: application,
        dedicationCount: 4
    )
    let record = try makeDataTestRecord(applicationId: application.id)
    let recordDocument = DedicationRecordDocument(record: record)

    #expect(try applicationDocument.domainValue(id: application.id) == application)
    #expect(
        try applicationDocument.summaryValue(id: application.id)
            == ApplicationSummary(application: application, dedicationCount: 4)
    )
    #expect(
        try recordDocument.domainValue(id: record.id, applicationId: application.id) == record
    )
    #expect(try roundTrip(applicationDocument) == applicationDocument)
    #expect(try roundTrip(recordDocument) == recordDocument)
}

@Test
func writtenApplicationFieldsLeaveCountersAndDatesToTheWriter() throws {
    let application = try makeDataTestApplication()

    #expect(
        Set(FirestoreDocumentData.application(application).keys) == [
            "bundleIdentifier", "defaultLanguage", "isActive", "name", "presentation",
            "supportedLanguages",
        ]
    )
    #expect(
        Set(FirestoreDocumentData.publishedApplication(application).keys) == [
            "defaultLanguage", "presentation", "revision", "schemaVersion", "supportedLanguages",
        ]
    )
}

@Test
func publicDedicationsAddOnlyVersionPositionAndDate() throws {
    let content = try makeDataTestContent()
    let stored = FirestoreDocumentData.content(content)
    let published = FirestoreDocumentData.publishedDedication(stored, sortOrder: 3)

    #expect(
        Set(stored.keys) == ["isFeatured", "placements", "translations", "typeId"]
    )
    #expect(
        Set(published.keys).subtracting(stored.keys) == [
            "publishedAt", "schemaVersion", "sortOrder",
        ])
}

@Test
func publicDocumentsRoundTripAndValidateSchemaVersion() throws {
    let application = try makeDataTestApplication()
    let content = try makeDataTestContent()
    let appDocument = try PublishedApplicationDocument(
        application: application,
        revision: dataTestDate
    )
    let dedicationDocument = PublishedDedicationDocument(
        content: content,
        sortOrder: 1,
        publishedAt: dataTestDate
    )
    let titles = ["en": "Memorial"]

    let decodedApp = try roundTrip(appDocument)
    let decodedDedication = try roundTrip(dedicationDocument)
    try decodedApp.validateSchemaVersion()

    #expect(decodedApp == appDocument)
    #expect(decodedDedication == dedicationDocument)
    #expect(decodedDedication.placements == [.dedicationsScreen, .splash])
    #expect(
        try decodedDedication.domainValue(
            id: DedicationID("data-test-dedication"),
            applicationId: application.id,
            typeTitles: titles
        )
            == PublishedDedication(
                id: DedicationID("data-test-dedication"),
                applicationId: application.id,
                typeId: content.typeId,
                typeTitles: [LanguageIdentifier("en"): "Memorial"],
                translations: content.translations,
                isFeatured: content.isFeatured,
                placements: content.placements,
                startDate: nil,
                endDate: nil,
                sortOrder: 1,
                publishedAt: dataTestDate
            )
    )
}

@Test
func inactiveContentCannotBeProjectedPublicly() throws {
    let active = try makeDataTestApplication()
    let inactive = try Application(
        id: active.id,
        name: active.name,
        bundleIdentifier: active.bundleIdentifier,
        supportedLanguages: active.supportedLanguages,
        defaultLanguage: active.defaultLanguage,
        isActive: false,
        createdAt: active.createdAt,
        updatedAt: active.updatedAt
    )

    #expect(throws: FirestoreSchemaError.inactiveContent) {
        try PublishedApplicationDocument(application: inactive, revision: dataTestDate)
    }
}

@Test
func initialDedicationTypesContainEnglishAndHebrewTitles() throws {
    let documents = try InitialDedicationTypes.documents(
        createdAt: dataTestDate,
        updatedAt: dataTestDate
    )
    let titles = Dictionary(uniqueKeysWithValues: documents.map { ($0.key.value, $0.value) })

    #expect(Set(titles.keys) == ["memorial", "recovery", "success", "merit"])
    #expect(titles["memorial"]?.localizedTitles == ["en": "Memorial", "he": "לעילוי נשמת"])
    #expect(titles["recovery"]?.localizedTitles == ["en": "Recovery", "he": "לרפואה שלמה"])
    #expect(titles["success"]?.localizedTitles == ["en": "Success", "he": "להצלחה"])
    #expect(titles["merit"]?.localizedTitles == ["en": "Merit", "he": "לזכות"])

    for (id, document) in documents {
        #expect(try roundTrip(document) == document)
        #expect(try document.domainValue(id: id).id == id)
    }
}

@Test
func administratorDocumentRoundTripsWithoutAuthenticationMetadata() throws {
    let document = AdministratorDocument(
        role: .administrator,
        isActive: true,
        createdAt: dataTestDate,
        updatedAt: dataTestDate
    )
    let fields = try jsonFields(document)

    #expect(try roundTrip(document) == document)
    #expect(Set(fields.keys) == ["createdAt", "isActive", "role", "updatedAt"])
    #expect(fields["email"] == nil)
}

@Test
func unsupportedPublishedSchemaVersionIsRejected() throws {
    let application = try makeDataTestApplication()
    let document = try PublishedApplicationDocument(
        application: application,
        revision: dataTestDate
    )
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    var fields = try #require(
        JSONSerialization.jsonObject(with: encoder.encode(document)) as? [String: Any]
    )
    fields["schemaVersion"] = 999
    let invalidData = try JSONSerialization.data(withJSONObject: fields)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .millisecondsSince1970
    let decoded = try decoder.decode(PublishedApplicationDocument.self, from: invalidData)

    #expect(throws: FirestoreSchemaError.unsupportedPublishedSchemaVersion(999)) {
        try decoded.validateSchemaVersion()
    }
}

private let dataTestDate = Date(timeIntervalSince1970: 1_700_200_000)

private func makeDataTestApplication() throws -> Application {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")
    return try Application(
        id: ApplicationID("data-test-app"),
        name: "Data Test App",
        bundleIdentifier: "com.example.data-test",
        supportedLanguages: [english, hebrew],
        defaultLanguage: english,
        isActive: true,
        createdAt: dataTestDate,
        updatedAt: dataTestDate
    )
}

private func makeDataTestContent() throws -> DedicationContent {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")
    return try DedicationContent(
        typeId: DedicationTypeID("memorial"),
        translations: [
            english: try DedicationTranslation(title: "In memory", name: "Example Person"),
            hebrew: try DedicationTranslation(title: "לעילוי נשמת", name: "ישראל ישראלי"),
        ],
        isFeatured: true,
        placements: [.splash, .dedicationsScreen],
        schedule: .permanent
    )
}

private func makeDataTestRecord(applicationId: ApplicationID) throws -> DedicationRecord {
    try DedicationRecord(
        newDraft: makeDataTestContent(),
        id: DedicationID("data-test-dedication"),
        applicationId: applicationId,
        sortOrder: 1,
        createdAt: dataTestDate
    )
}

private func roundTrip<Value: Codable>(_ value: Value) throws -> Value {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .millisecondsSince1970
    return try decoder.decode(Value.self, from: encoder.encode(value))
}

private func jsonFields<Value: Encodable>(_ value: Value) throws -> [String: Any] {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .millisecondsSince1970
    let data = try encoder.encode(value)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

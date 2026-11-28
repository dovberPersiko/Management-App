import DedicationsDomain
import Foundation
import Testing

@testable import DedicationsData

@Test
func administrativeDocumentsRoundTripThroughDomainAndCodable() throws {
    let application = try makeDataTestApplication()
    let dedication = try makeDataTestDedication(applicationId: application.id)
    let applicationDocument = AdministrativeApplicationDocument(
        application: application,
        activeDedicationCount: 4,
        featuredDedicationCount: 2
    )
    let dedicationDocument = AdministrativeDedicationDocument(dedication: dedication)

    #expect(try applicationDocument.domainValue(id: application.id) == application)
    #expect(
        try applicationDocument.summaryValue(id: application.id)
            == ApplicationSummary(
                application: application,
                activeDedicationCount: 4,
                featuredDedicationCount: 2
            )
    )
    #expect(
        try dedicationDocument.domainValue(
            id: dedication.id,
            applicationId: application.id
        ) == dedication
    )
    #expect(try roundTrip(applicationDocument) == applicationDocument)
    #expect(try roundTrip(dedicationDocument) == dedicationDocument)
}

@Test
func applicationUpdatesDoNotOverwriteDenormalizedCounts() throws {
    let application = try makeDataTestApplication()
    let update = FirestoreDocumentData.administrativeApplicationUpdate(application)

    #expect(
        Set(update.keys) == [
            "bundleIdentifier", "defaultLanguage", "isActive", "name",
            "supportedLanguages", "updatedAt",
        ]
    )
    #expect(update["activeDedicationCount"] == nil)
    #expect(update["featuredDedicationCount"] == nil)
    #expect(update["createdAt"] == nil)
}

@Test
func publishedProjectionContainsNoAdministrativeMetadata() throws {
    let application = try makeDataTestApplication()
    let dedication = try makeDataTestDedication(applicationId: application.id)
    let dedicationType = try makeDataTestDedicationType()
    let applicationDocument = try PublishedApplicationDocument(
        application: application,
        publishedAt: dataTestDate
    )
    let dedicationDocument = try PublishedDedicationDocument(
        dedication: dedication,
        dedicationType: dedicationType,
        publishedAt: dataTestDate
    )

    let applicationFields = try jsonFields(applicationDocument)
    let dedicationFields = try jsonFields(dedicationDocument)

    #expect(
        Set(applicationFields.keys) == [
            "defaultLanguage", "publishedAt", "schemaVersion", "supportedLanguages",
        ])
    #expect(
        Set(dedicationFields.keys) == [
            "isFeatured", "placements", "publishedAt", "schemaVersion", "sortOrder",
            "translations", "typeId", "typeTitles",
        ])
    #expect(dedicationFields["isActive"] == nil)
    #expect(dedicationFields["createdAt"] == nil)
    #expect(dedicationFields["updatedAt"] == nil)
    #expect(dedicationFields["applicationId"] == nil)
}

@Test
func publicDocumentsRoundTripAndValidateSchemaVersion() throws {
    let application = try makeDataTestApplication()
    let dedication = try makeDataTestDedication(applicationId: application.id)
    let dedicationType = try makeDataTestDedicationType()
    let appDocument = try PublishedApplicationDocument(
        application: application,
        publishedAt: dataTestDate
    )
    let dedicationDocument = try PublishedDedicationDocument(
        dedication: dedication,
        dedicationType: dedicationType,
        publishedAt: dataTestDate
    )

    let decodedApp = try roundTrip(appDocument)
    let decodedDedication = try roundTrip(dedicationDocument)
    try decodedApp.validateSchemaVersion()
    try decodedDedication.validateSchemaVersion()

    #expect(decodedApp == appDocument)
    #expect(decodedDedication == dedicationDocument)
    #expect(decodedDedication.placements == [.dedicationsScreen, .splash])
    #expect(
        try decodedDedication.domainValue(
            id: dedication.id,
            applicationId: application.id
        )
            == PublishedDedication(
                id: dedication.id,
                applicationId: application.id,
                typeId: dedication.typeId,
                typeTitles: dedicationType.localizedTitles,
                translations: dedication.translations,
                isFeatured: dedication.isFeatured,
                placements: dedication.placements,
                startDate: dedication.startDate,
                endDate: dedication.endDate,
                sortOrder: dedication.sortOrder,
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
        try PublishedApplicationDocument(application: inactive, publishedAt: dataTestDate)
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
        publishedAt: dataTestDate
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

private func makeDataTestDedication(applicationId: ApplicationID) throws -> Dedication {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")
    return try Dedication(
        id: DedicationID("data-test-dedication"),
        applicationId: applicationId,
        typeId: DedicationTypeID("memorial"),
        translations: [
            english: try DedicationTranslation(title: "In memory", name: "Example Person"),
            hebrew: try DedicationTranslation(title: "לעילוי נשמת", name: "ישראל ישראלי"),
        ],
        isFeatured: true,
        placements: [.splash, .dedicationsScreen],
        isActive: true,
        startDate: nil,
        endDate: nil,
        sortOrder: 1,
        createdAt: dataTestDate,
        updatedAt: dataTestDate
    )
}

private func makeDataTestDedicationType() throws -> DedicationType {
    let english = try LanguageIdentifier("en")
    let hebrew = try LanguageIdentifier("he")
    return try DedicationType(
        id: DedicationTypeID("memorial"),
        localizedTitles: [english: "Memorial", hebrew: "לעילוי נשמת"],
        sortOrder: 0,
        isActive: true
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

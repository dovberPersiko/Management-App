import DedicationsTestSupport
import Foundation
import Testing

@testable import DedicationsDomain

@Test
func administrativeRepositoriesSupportReplaceableCRUDImplementations() async throws {
    let application = try makeRepositoryTestApplication()
    let dedicationType = try makeRepositoryTestDedicationType()

    let applications: any ApplicationsRepository = try InMemoryApplicationsRepository()
    let types: any DedicationTypesRepository = try InMemoryDedicationTypesRepository()

    try await applications.save(application)
    try await types.save(dedicationType)

    #expect(try await applications.application(id: application.id) == application)
    #expect(try await types.dedicationType(id: dedicationType.id) == dedicationType)

    try await applications.deleteApplication(id: application.id)
    try await types.deleteDedicationType(id: dedicationType.id)

    #expect(try await applications.applications().isEmpty)
    #expect(try await types.dedicationTypes().isEmpty)
}

@Test
func missingAdministrativeRecordUsesDomainError() async throws {
    let repository: any ApplicationsRepository = try InMemoryApplicationsRepository()
    let id = try ApplicationID("missing")

    await #expect(throws: RepositoryError.notFound(resource: .application, id: id.value)) {
        try await repository.application(id: id)
    }
}

@Test
func authenticationRepositoryCanBeReplacedWithoutFirebase() async throws {
    let session = try AuthenticationSession(
        id: "admin-one",
        email: "admin@example.com",
        displayName: "Admin"
    )
    let repository: any AuthenticationRepository = InMemoryAuthenticationRepository(
        expectedEmail: "admin@example.com",
        expectedPassword: "test-password",
        signInSession: session
    )

    #expect(try await repository.currentSession() == nil)
    #expect(
        try await repository.signIn(
            email: "admin@example.com",
            password: "test-password"
        ) == session
    )
    #expect(try await repository.currentSession() == session)
    try await repository.signOut()
    #expect(try await repository.currentSession() == nil)
}

@Test
func applicationCreationRejectsDuplicateStableIdentifier() async throws {
    let application = try makeRepositoryTestApplication()
    let repository: any ApplicationsRepository = try InMemoryApplicationsRepository()

    try await repository.create(application)

    await #expect(
        throws: RepositoryError.conflict(
            resource: .application,
            id: application.id.value
        )
    ) {
        try await repository.create(application)
    }
}

@Test
func publicRepositoryIsReadOnlyAndReplaceable() async throws {
    let application = try makeRepositoryTestApplication()
    let dedication = try makeRepositoryTestPublishedDedication(applicationId: application.id)
    let repository: any PublishedDedicationsRepository =
        InMemoryPublishedDedicationsRepository(dedications: [dedication])

    let published = try await repository.publishedDedications(applicationId: application.id)

    #expect(published == [dedication])
}

@Test
func cacheCanBeReplacedWithActorBackedImplementation() async throws {
    let application = try makeRepositoryTestApplication()
    let dedication = try makeRepositoryTestPublishedDedication(applicationId: application.id)
    let cache: any DedicationsCache = InMemoryDedicationsCache()

    #expect(try await cache.cachedDedications(applicationId: application.id) == nil)
    try await cache.store([dedication], applicationId: application.id)
    #expect(try await cache.cachedDedications(applicationId: application.id) == [dedication])
    try await cache.removeDedications(applicationId: application.id)
    #expect(try await cache.cachedDedications(applicationId: application.id) == nil)
}

private func makeRepositoryTestPublishedDedication(
    applicationId: ApplicationID
) throws -> PublishedDedication {
    let english = try LanguageIdentifier("en")
    return try PublishedDedication(
        id: DedicationID("repository-test-dedication"),
        applicationId: applicationId,
        typeId: DedicationTypeID("repository-test-type"),
        typeTitles: [english: "For success"],
        translations: [
            english: try DedicationTranslation(title: "For success", name: "Example Person")
        ],
        isFeatured: true,
        placements: [.splash],
        startDate: nil,
        endDate: nil,
        sortOrder: 0,
        publishedAt: repositoryTestDate
    )
}

private let repositoryTestDate = Date(timeIntervalSince1970: 1_700_100_000)

private func makeRepositoryTestApplication() throws -> Application {
    let english = try LanguageIdentifier("en")
    return try Application(
        id: ApplicationID("repository-test-app"),
        name: "Repository Test App",
        bundleIdentifier: "com.example.repository-test",
        supportedLanguages: [english],
        defaultLanguage: english,
        isActive: true,
        createdAt: repositoryTestDate,
        updatedAt: repositoryTestDate
    )
}

private func makeRepositoryTestDedicationType() throws -> DedicationType {
    let english = try LanguageIdentifier("en")
    return try DedicationType(
        id: DedicationTypeID("repository-test-type"),
        localizedTitles: [english: "For success"],
        sortOrder: 0,
        isActive: true
    )
}

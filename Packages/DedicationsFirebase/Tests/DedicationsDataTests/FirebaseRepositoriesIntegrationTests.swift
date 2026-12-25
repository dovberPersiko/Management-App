import DedicationsDomain
import DedicationsRepositoryContracts
@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseCore
@preconcurrency import FirebaseFirestore
import Foundation
import Testing

@testable import DedicationsData

/// Refuses to run against any project but the one the emulators serve.
private func requireEmulatorProject(_ projectID: String?) throws {
    guard projectID == FirebaseBackendEnvironment.emulatorProjectID else {
        throw ForeignFirebaseProject(projectID: projectID)
    }
}

/// The configured Firebase project is not the emulator project.
private struct ForeignFirebaseProject: Error {
    let projectID: String?
}

@Test
func integrationTestsRefuseOtherProjects() {
    for projectID in ["dedications-staging", "dedications-production", "demo-another", nil] {
        #expect(throws: ForeignFirebaseProject.self) { try requireEmulatorProject(projectID) }
    }
}

@Suite(
    .serialized,
    .enabled(
        if: ProcessInfo.processInfo.environment["DEDICATIONS_RUN_FIREBASE_INTEGRATION_TESTS"] == "1"
    )
)
@MainActor
struct FirebaseRepositoriesIntegrationTests {
    nonisolated private static let projectID = FirebaseBackendEnvironment.emulatorProjectID
    private static let adminEmail = "repository-admin@example.com"
    private static let password = "local-test-password"
    private static let firebaseConfiguration: Void = FirebaseBootstrap.configure(
        environment: .emulators()
    )

    init() async throws {
        _ = Self.firebaseConfiguration
        // `configure` keeps an app that already exists, so check what is really configured
        // before anything is written or deleted.
        try requireEmulatorProject(FirebaseApp.app()?.options.projectID)
        try? Auth.auth().signOut()
        try await Self.delete(
            "http://127.0.0.1:9099/emulator/v1/projects/\(Self.projectID)/accounts"
        )
        try await Self.delete(
            "http://127.0.0.1:8080/emulator/v1/projects/\(Self.projectID)/databases/(default)/documents"
        )
    }

    @Test
    func repositoriesPerformCRUDAndMaintainPublicProjection() async throws {
        let authentication = try await authorizeAdministrator()
        let session = try await authentication.signIn(
            email: Self.adminEmail,
            password: Self.password
        )
        #expect(session.email == Self.adminEmail)
        #expect(try await FirebaseAuthenticationRepository().currentSession() == session)

        let applications = FirebaseApplicationsRepository()
        let types = FirebaseDedicationTypesRepository()
        let dedications = FirebaseDedicationsRepository()
        let published = FirebasePublishedDedicationsRepository()
        let application = try makeApplication(isActive: true)
        let dedicationType = try makeDedicationType(title: "Memorial")
        let dedication = try makeDedication(applicationID: application.id, sortOrder: 2)

        try await types.save(dedicationType)
        try await applications.create(application)
        await #expect(
            throws: RepositoryError.conflict(
                resource: .application,
                id: application.id.value
            )
        ) {
            try await applications.create(application)
        }
        try await dedications.save(dedication)

        #expect(try await applications.applications().map(\.id) == [application.id])
        let summary = try #require(try await applications.applicationSummaries().first)
        #expect(summary.activeDedicationCount == 1)
        #expect(summary.featuredDedicationCount == 1)
        #expect(try await types.dedicationTypes().map(\.id) == [dedicationType.id])
        #expect(
            try await dedications.dedications(applicationId: application.id).map(\.id)
                == [dedication.id]
        )

        let storedApplication = try await applications.application(id: application.id)
        let storedDedication = try await dedications.dedication(
            id: dedication.id,
            applicationId: application.id
        )
        #expect(storedApplication.createdAt <= storedApplication.updatedAt)
        #expect(storedDedication.createdAt <= storedDedication.updatedAt)

        try await authentication.signOut()
        var publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.count == 1)
        #expect(publicValues[0].sortOrder == 2)
        #expect(publicValues[0].typeTitles[try LanguageIdentifier("en")] == "Memorial")
        _ = try await authentication.signIn(
            email: Self.adminEmail,
            password: Self.password
        )

        let updatedType = try makeDedicationType(title: "In Memoriam")
        try await types.save(updatedType)
        publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues[0].typeTitles[try LanguageIdentifier("en")] == "In Memoriam")

        let inactiveApplication = try makeApplication(isActive: false)
        try await applications.save(inactiveApplication)
        #expect(try await published.publishedDedications(applicationId: application.id).isEmpty)

        let updatedDedication = try makeDedication(
            applicationID: application.id,
            sortOrder: 9
        )
        try await dedications.save(updatedDedication)
        try await applications.save(application)
        publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.map(\.sortOrder) == [9])

        try await dedications.deleteDedication(
            id: dedication.id,
            applicationId: application.id
        )
        let emptySummary = try #require(try await applications.applicationSummaries().first)
        #expect(emptySummary.activeDedicationCount == 0)
        #expect(emptySummary.featuredDedicationCount == 0)
        #expect(try await published.publishedDedications(applicationId: application.id).isEmpty)
        try await applications.deleteApplication(id: application.id)
        try await types.deleteDedicationType(id: dedicationType.id)

        await #expect(
            throws: RepositoryError.notFound(resource: .application, id: application.id.value)
        ) {
            try await applications.application(id: application.id)
        }
        await #expect(
            throws: RepositoryError.notFound(
                resource: .dedicationType,
                id: dedicationType.id.value
            )
        ) {
            try await types.dedicationType(id: dedicationType.id)
        }

        try await authentication.signOut()
        #expect(try await authentication.currentSession() == nil)
    }

    @Test
    func repositoriesMapAuthorizationAndConflictFailures() async throws {
        _ = try await Auth.auth().createUser(
            withEmail: "ordinary-user@example.com",
            password: Self.password
        )
        let applications = FirebaseApplicationsRepository()

        await #expect(throws: RepositoryError.forbidden) {
            try await applications.applications()
        }

        let authentication = FirebaseAuthenticationRepository()
        try await authentication.signOut()
        await #expect(throws: AuthenticationError.invalidCredentials) {
            try await authentication.signIn(
                email: "ordinary-user@example.com",
                password: "wrong-password"
            )
        }
        await #expect(throws: AuthenticationError.notAuthorized) {
            try await authentication.signIn(
                email: "ordinary-user@example.com",
                password: Self.password
            )
        }
        #expect(Auth.auth().currentUser == nil)

        let administrator = try await authorizeAdministrator()
        _ = try await administrator.signIn(
            email: Self.adminEmail,
            password: Self.password
        )
        let application = try makeApplication(isActive: false)
        let type = try makeDedicationType(title: "Memorial")
        let dedication = try makeDedication(applicationID: application.id, sortOrder: 0)
        let types = FirebaseDedicationTypesRepository()
        let dedications = FirebaseDedicationsRepository()
        // One expectation per write, so that a failure names the write that was refused.
        await #expect(throws: Never.self) { try await types.save(type) }
        await #expect(throws: Never.self) { try await applications.save(application) }
        await #expect(throws: Never.self) { try await dedications.save(dedication) }

        await #expect(
            throws: RepositoryError.conflict(resource: .application, id: application.id.value)
        ) {
            try await applications.deleteApplication(id: application.id)
        }
        await #expect(
            throws: RepositoryError.conflict(resource: .dedicationType, id: type.id.value)
        ) {
            try await types.deleteDedicationType(id: type.id)
        }
    }

    @Test
    func cancelledRepositoryOperationThrowsCancellation() async throws {
        let task = Task {
            try await FirebaseApplicationsRepository().applications()
        }
        task.cancel()

        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }

    @Test(arguments: AuthenticationContract.allCases)
    func authenticationMeetsContract(_ scenario: AuthenticationContract) async throws {
        try await scenario.verify { email, password in
            let credential = try await Auth.auth().createUser(withEmail: email, password: password)
            try await Self.writeAdministrator(uid: credential.user.uid)
            try Auth.auth().signOut()
            return await FirebaseAuthenticationRepository()
        }
    }

    @Test
    func disabledAccountIsRefused() async throws {
        let credential = try await Auth.auth().createUser(
            withEmail: Self.adminEmail,
            password: Self.password
        )
        try await Self.writeAdministrator(uid: credential.user.uid)
        try Auth.auth().signOut()
        try await Self.request(
            "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/\(Self.projectID)/accounts:update",
            method: "POST",
            body: JSONSerialization.data(
                withJSONObject: ["localId": credential.user.uid, "disableUser": true]
                    as [String: Any]
            )
        )

        let authentication = FirebaseAuthenticationRepository()
        await #expect(throws: AuthenticationError.accountDisabled) {
            try await authentication.signIn(email: Self.adminEmail, password: Self.password)
        }
        #expect(Auth.auth().currentUser == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func removingTheGrantEndsAnOpenSession() async throws {
        let authentication = try await authorizeAdministrator()
        var states = authentication.authenticationStates().makeAsyncIterator()
        #expect(await states.next() == .signedOut(reason: nil))
        let session = try await authentication.signIn(
            email: Self.adminEmail,
            password: Self.password
        )
        #expect(await states.next() == .signedIn(session))

        try await Self.writeAdministrator(uid: session.id, isActive: false)

        #expect(await states.next() == .signedOut(reason: .notAuthorized))
        #expect(Auth.auth().currentUser == nil)
        await #expect(throws: RepositoryError.self) {
            try await FirebaseApplicationsRepository().applications()
        }
    }

    private func authorizeAdministrator() async throws -> FirebaseAuthenticationRepository {
        let credential = try await Auth.auth().createUser(
            withEmail: Self.adminEmail,
            password: Self.password
        )
        try await Self.writeAdministrator(uid: credential.user.uid)
        try Auth.auth().signOut()
        return FirebaseAuthenticationRepository()
    }

    private func makeApplication(isActive: Bool) throws -> Application {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        return try Application(
            id: ApplicationID("integration-app"),
            name: "Integration App",
            bundleIdentifier: "com.example.integration",
            supportedLanguages: [english, hebrew],
            defaultLanguage: english,
            isActive: isActive,
            createdAt: now,
            updatedAt: now
        )
    }

    private func makeDedicationType(title: String) throws -> DedicationType {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        return try DedicationType(
            id: DedicationTypeID("memorial"),
            localizedTitles: [english: title, hebrew: "לעילוי נשמת"],
            sortOrder: 0,
            isActive: true
        )
    }

    private func makeDedication(
        applicationID: ApplicationID,
        sortOrder: Int
    ) throws -> Dedication {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        return try Dedication(
            id: DedicationID("integration-dedication"),
            applicationId: applicationID,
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
            sortOrder: sortOrder,
            createdAt: now,
            updatedAt: now
        )
    }

    nonisolated private static func writeAdministrator(uid: String, isActive: Bool = true)
        async throws
    {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let body: [String: Any] = [
            "fields": [
                "role": ["stringValue": "administrator"],
                "isActive": ["booleanValue": isActive],
                "createdAt": ["timestampValue": timestamp],
                "updatedAt": ["timestampValue": timestamp],
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: body)
        try await request(
            "http://127.0.0.1:8080/v1/projects/\(projectID)/databases/(default)/documents/admins/\(uid)",
            method: "PATCH",
            body: data
        )
    }

    /// Clears emulator data. The emulator answers 499 when clearing meets a client stream that
    /// is just closing, and clearing again is harmless, so it gets a few attempts.
    private static func delete(_ url: String) async throws {
        for _ in 1..<3 {
            do {
                return try await request(url, method: "DELETE", body: nil)
            } catch let error as EmulatorRequestError where error.status == 499 {
                try await Task.sleep(for: .milliseconds(500))
            }
        }
        try await request(url, method: "DELETE", body: nil)
    }

    nonisolated private static func request(
        _ url: String,
        method: String,
        body: Data?
    ) async throws {
        var request = URLRequest(url: try #require(URL(string: url)))
        request.httpMethod = method
        request.httpBody = body
        request.setValue("Bearer owner", forHTTPHeaderField: "Authorization")
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (responseBody, response) = try await URLSession.shared.data(for: request)
        let httpResponse = try #require(response as? HTTPURLResponse)
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw EmulatorRequestError(
                request: "\(method) \(url)",
                status: httpResponse.statusCode,
                body: String(decoding: responseBody, as: UTF8.self)
            )
        }
    }

    /// An emulator administration request that failed, with what the emulator answered.
    private struct EmulatorRequestError: Error, CustomStringConvertible {
        let request: String
        let status: Int
        let body: String

        var description: String {
            "\(request) returned \(status): \(body)"
        }
    }
}

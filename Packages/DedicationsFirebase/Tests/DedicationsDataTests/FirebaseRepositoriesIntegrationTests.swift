import DedicationsDomain
import DedicationsKit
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
    private static let firebaseConfiguration: Void = {
        // A write made right after signing in has twice reported a conflict with itself. The
        // log then shows whether Firestore ran it again.
        Firestore.enableLogging(true)
        FirebaseBootstrap.configure(environment: .emulators())
    }()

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
    func repositoriesMaintainThePublicProjection() async throws {
        let authentication = try await signInAdministrator()
        #expect(try await FirebaseAuthenticationRepository().currentSession() != nil)

        let applications = FirebaseApplicationsRepository()
        let types = FirebaseDedicationTypesRepository()
        let records = FirebaseDedicationRecordsRepository()
        let published = FirebasePublishedDedicationsRepository()
        let application = try makeApplication(isActive: true)
        let type = try makeDedicationType(title: "Memorial")
        let english = try LanguageIdentifier("en")

        try await types.save(type)
        try await applications.create(application)
        let draft = try await records.create(
            makeContent(), id: DedicationID("integration-dedication"),
            applicationId: application.id)
        #expect(try await published.publishedDedications(applicationId: application.id).isEmpty)
        let visible = try await records.publish(draft.reference)

        try await authentication.signOut()
        var publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.map(\.id) == [draft.id])
        #expect(publicValues.first?.typeTitles[english] == "Memorial")
        _ = try await authentication.signIn(email: Self.adminEmail, password: Self.password)

        // Renaming a type leaves the dedications public, under the new name.
        try await types.save(makeDedicationType(title: "In Memoriam"))
        publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.first?.typeTitles[english] == "In Memoriam")

        try await applications.save(makeApplication(isActive: false))
        #expect(try await published.publishedDedications(applicationId: application.id).isEmpty)
        try await applications.save(application)
        #expect(
            try await published.publishedDedications(applicationId: application.id).count == 1)

        // Editing a published record and moving it leave stored content as it was published.
        let edited = try await records.updateDraft(
            makeContent(name: "Edited"), of: visible.reference)
        let second = try await records.create(
            makeContent(), id: DedicationID("second-dedication"), applicationId: application.id)
        try await records.move(second.id, after: nil, applicationId: application.id)
        try await records.move(edited.id, after: nil, applicationId: application.id)
        publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.first?.translations[english]?.name == "Example Person")
        let republished = try await records.publish(edited.reference)
        publicValues = try await published.publishedDedications(applicationId: application.id)
        #expect(publicValues.first?.translations[english]?.name == "Edited")

        let deleted = try await records.delete(republished.reference)
        #expect(try await published.publishedDedications(applicationId: application.id).isEmpty)
        try await records.deletePermanently(deleted.reference)
        let other = try await records.delete(second.reference)
        try await records.deletePermanently(other.reference)

        #expect(try await applications.applicationSummaries().first?.dedicationCount == 0)
        try await applications.deleteApplication(id: application.id)
        try await types.deleteDedicationType(id: type.id)
        await #expect(
            throws: RepositoryError.notFound(resource: .application, id: application.id.value)
        ) {
            try await applications.application(id: application.id)
        }

        try await authentication.signOut()
        #expect(try await authentication.currentSession() == nil)
    }

    @Test
    func simultaneousChangesKeepTheCountersCorrect() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await applications.create(application)
        let content = try makeContent()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for number in 1...4 {
                group.addTask {
                    _ = try await records.create(
                        content, id: DedicationID("record-\(number)"),
                        applicationId: application.id)
                }
            }
            try await group.waitForAll()
        }
        #expect(try await applications.applicationSummaries().first?.dedicationCount == 4)
        #expect(try await Self.referenceCount(of: "memorial") == 4)

        // Two saves of the same version: one wins and the other is told that it is stale.
        let stored = try await records.record(
            id: DedicationID("record-1"), applicationId: application.id)
        let changed = try makeContent(name: "Changed")
        let save: @Sendable () async -> RepositoryError? = {
            do {
                _ = try await records.updateDraft(changed, of: stored.reference)
                return nil
            } catch {
                return error as? RepositoryError ?? .operationFailed(reason: "\(error)")
            }
        }
        async let first = save()
        async let second = save()
        let failures = await [first, second].compactMap { $0 }
        #expect(failures == [.conflict(resource: .dedication, id: "record-1")])
    }

    @Test
    func twoAdministratorsCannotTakeTheSameIdentifier() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let create: @Sendable (Application) async -> Bool = {
            (try? await applications.create($0)) != nil
        }

        let sameID = try makeApplication(isActive: true)
        async let first = create(sameID)
        async let second = create(sameID)
        #expect(await [first, second].filter(\.self).count == 1)

        let left = try makeApplication(
            id: "left-app", bundleIdentifier: "com.example.shared", isActive: true)
        let right = try makeApplication(
            id: "right-app", bundleIdentifier: "com.example.Shared", isActive: true)
        async let third = create(left)
        async let fourth = create(right)
        #expect(await [third, fourth].filter(\.self).count == 1)
    }

    @Test
    func anApplicationWithARemovedDedicationCannotBeDeleted() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await applications.create(application)
        let draft = try await records.create(
            makeContent(), id: DedicationID("removed-dedication"), applicationId: application.id)
        _ = try await records.delete(draft.reference)

        await #expect(
            throws: RepositoryError.conflict(resource: .application, id: application.id.value)
        ) {
            try await applications.deleteApplication(id: application.id)
        }
    }

    /// Positions without any gap leave no room nearby, so the whole list is renumbered in more
    /// than one transaction before the move.
    @Test
    func renumberingALongListKeepsItsOrder() async throws {
        _ = try await signInAdministrator()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await FirebaseApplicationsRepository().create(application)
        var ids: [DedicationID] = []
        for number in 1...12 {
            let record = try await records.create(
                makeContent(), id: DedicationID("record-\(number)"),
                applicationId: application.id)
            _ = try await records.publish(record.reference)
            ids.append(record.id)
        }

        let path = "apps/\(application.id.value)/dedications"
        for (position, id) in ids.enumerated() {
            for collection in [path, "publishedApps/\(application.id.value)/dedications"] {
                try await Self.writeSortOrder(position, at: "\(collection)/\(id.value)")
            }
        }

        try await records.move(ids[11], after: nil, applicationId: application.id)

        let expected = [ids[11]] + ids.dropLast()
        #expect(
            try await records.records(applicationId: application.id).map(\.id) == expected)
        #expect(
            try await FirebasePublishedDedicationsRepository()
                .publishedDedications(applicationId: application.id).map(\.id) == expected)
    }

    /// All of them update the same counters, so all but one are refused at first.
    @Test
    func simultaneousCreatesAllSucceed() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await applications.create(application)
        let content = try makeContent()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for number in 1...5 {
                group.addTask {
                    _ = try await records.create(
                        content, id: DedicationID("record-\(number)"),
                        applicationId: application.id)
                }
            }
            try await group.waitForAll()
        }

        #expect(try await applications.applicationSummaries().first?.dedicationCount == 5)
        #expect(try await Self.referenceCount(of: "memorial") == 5)
    }

    @Test
    func clientAppsReceiveTheOrderSetInTheList() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await applications.create(application)
        for number in 1...3 {
            let record = try await records.create(
                makeContent(), id: DedicationID("record-\(number)"),
                applicationId: application.id)
            _ = try await records.publish(record.reference)
        }

        try await records.move(
            DedicationID("record-3"), after: nil, applicationId: application.id)
        try await records.move(
            DedicationID("record-1"), after: DedicationID("record-2"),
            applicationId: application.id)

        let listed = try await records.records(applicationId: application.id).map(\.id)
        let received = try await FirebasePublishedDedicationsRepository()
            .publishedDedications(applicationId: application.id)
            .sorted { ($0.sortOrder, $0.id.value) < ($1.sortOrder, $1.id.value) }
            .map(\.id)
        #expect(listed.map(\.value) == ["record-3", "record-2", "record-1"])
        #expect(received == listed)
    }

    @Test
    func simultaneousMixedChangesEndConsistent() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let types = FirebaseDedicationTypesRepository()
        let application = try makeApplication(isActive: true)
        try await types.save(makeDedicationType(title: "Memorial"))
        try await types.save(makeDedicationType(id: "healing", title: "Healing"))
        try await applications.create(application)
        var created: [DedicationRecord] = []
        for number in 1...5 {
            var record = try await records.create(
                makeContent(), id: DedicationID("record-\(number)"),
                applicationId: application.id)
            if number <= 4 {
                record = try await records.publish(record.reference)
            }
            created.append(record)
        }
        let initial = created
        let retyped = try makeContent(typeId: "healing")
        let added = try makeContent()

        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                _ = try await records.create(
                    added, id: DedicationID("record-6"), applicationId: application.id)
            }
            group.addTask {
                let deleted = try await records.delete(initial[0].reference)
                try await records.deletePermanently(deleted.reference)
            }
            group.addTask {
                let updated = try await records.updateDraft(retyped, of: initial[1].reference)
                _ = try await records.publish(updated.reference)
            }
            group.addTask {
                try await records.move(
                    initial[3].id, after: nil, applicationId: application.id)
            }
            try await group.waitForAll()
        }

        #expect(try await applications.applicationSummaries().first?.dedicationCount == 5)
        #expect(try await Self.referenceCount(of: "memorial") == 4)
        #expect(try await Self.referenceCount(of: "healing") == 1)
        let stored = try await records.records(applicationId: application.id)
        #expect(stored.first?.id == initial[3].id)
        let visible = stored.filter { $0.status == .published && $0.deletedAt == nil }
        let published = try await FirebasePublishedDedicationsRepository()
            .publishedDedications(applicationId: application.id)
        #expect(published.map(\.id) == visible.map(\.id))
        #expect(
            published.map(\.translations) == visible.map { $0.published?.translations ?? [:] })
    }

    @Test
    func archivingAndReorderingTypesAtTheSameTimeKeepsBoth() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let types = FirebaseDedicationTypesRepository()
        let application = try makeApplication(isActive: true)
        try await types.save(makeDedicationType(title: "Memorial"))
        try await types.save(makeDedicationType(id: "healing", title: "Healing"))
        try await types.moveDedicationType(
            id: DedicationTypeID("healing"), after: DedicationTypeID("memorial"))
        try await applications.create(application)
        _ = try await records.create(
            makeContent(), id: DedicationID("record"), applicationId: application.id)
        let memorial = try await types.dedicationType(id: DedicationTypeID("memorial"))
        let archived = try DedicationType(
            id: memorial.id,
            localizedTitles: memorial.localizedTitles,
            sortOrder: memorial.sortOrder,
            isActive: false
        )

        let healing = try DedicationTypeID("healing")
        async let archiving: Void = types.save(archived)
        async let moving: Void = types.moveDedicationType(id: memorial.id, after: healing)
        _ = try await (archiving, moving)

        let stored = try await types.dedicationTypes()
        #expect(stored.map(\.id.value) == ["healing", "memorial"])
        #expect(stored.last?.isActive == false)
        #expect(try await types.referenceCounts() == [healing: 0, memorial.id: 1])
        #expect(try await Self.referenceCount(of: "memorial") == 1)
        await #expect(throws: RepositoryError.self) {
            try await types.deleteDedicationType(id: memorial.id)
        }
    }

    @Test
    func changingTheTypeOfADedicationMovesItsReference() async throws {
        _ = try await signInAdministrator()
        let types = FirebaseDedicationTypesRepository()
        let records = FirebaseDedicationRecordsRepository()
        let application = try makeApplication(isActive: true)
        try await types.save(makeDedicationType(title: "Memorial"))
        try await types.save(makeDedicationType(id: "merit", title: "Merit"))
        try await FirebaseApplicationsRepository().create(application)
        let draft = try await records.create(
            makeContent(), id: DedicationID("integration-dedication"),
            applicationId: application.id)
        let published = try await records.publish(draft.reference)

        let edited = try await records.updateDraft(
            makeContent(typeId: "merit"), of: published.reference)
        #expect(try await Self.referenceCount(of: "memorial") == 1)
        #expect(try await Self.referenceCount(of: "merit") == 1)

        _ = try await records.publish(edited.reference)
        #expect(try await Self.referenceCount(of: "memorial") == 0)
        #expect(try await Self.referenceCount(of: "merit") == 1)
        try await types.deleteDedicationType(id: DedicationTypeID("memorial"))
        await #expect(
            throws: RepositoryError.conflict(resource: .dedicationType, id: "merit")
        ) {
            try await types.deleteDedicationType(id: DedicationTypeID("merit"))
        }
    }

    @Test
    func changingABundleIdentifierReleasesTheOldOne() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let original = try makeApplication(isActive: true)
        let other = try makeApplication(id: "other-app", isActive: true)
        try await applications.create(original)
        await #expect(
            throws: RepositoryError.conflict(
                resource: .bundleIdentifier, id: other.bundleIdentifier)
        ) {
            try await applications.create(other)
        }

        try await applications.save(
            makeApplication(bundleIdentifier: "com.example.renamed", isActive: true))
        try await applications.create(other)
    }

    /// The offline state of the admin app depends on this error.
    @Test(.timeLimit(.minutes(1)))
    func losingTheConnectionIsReportedAsUnavailableAndRetryRecovers() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        try await Firestore.firestore().disableNetwork()
        await #expect(throws: RepositoryError.unavailable) {
            try await applications.applicationSummaries()
        }

        try await Firestore.firestore().enableNetwork()
        #expect(try await applications.applicationSummaries().isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingATaskStopsItsListener() async throws {
        _ = try await signInAdministrator()
        let records = FirebaseDedicationRecordsRepository()
        let application = try ApplicationID("integration-app")
        let (received, continuation) = AsyncStream<Void>.makeStream()
        let observation = Task {
            for try await _ in await records.recordChanges(applicationId: application) {
                continuation.yield()
            }
        }
        var first = received.makeAsyncIterator()
        _ = await first.next()
        #expect(records.observerCount == 1)

        observation.cancel()
        _ = await observation.result
        while records.observerCount > 0 {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test(arguments: ApplicationsContract.allCases)
    func applicationsMeetContract(_ scenario: ApplicationsContract) async throws {
        _ = try await signInAdministrator()
        try await scenario.verify { FirebaseApplicationsRepository() }
    }

    @Test(arguments: DedicationTypesContract.allCases)
    func dedicationTypesMeetContract(_ scenario: DedicationTypesContract) async throws {
        _ = try await signInAdministrator()
        try await scenario.verify { FirebaseDedicationTypesRepository() }
    }

    @Test(arguments: DedicationRecordsContract.allCases)
    func dedicationRecordsMeetContract(_ scenario: DedicationRecordsContract) async throws {
        _ = try await signInAdministrator()
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await scenario.verify { applications in
            let repository = FirebaseApplicationsRepository()
            for application in applications {
                try await repository.create(application)
            }
            return FirebaseDedicationRecordsRepository()
        }
    }

    @Test(arguments: PublishedDedicationsContract.allCases)
    func publishedDedicationsMeetContract(
        _ scenario: PublishedDedicationsContract
    ) async throws {
        let authentication = try await signInAdministrator()
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        try await scenario.verify { published in
            let applications = FirebaseApplicationsRepository()
            let records = FirebaseDedicationRecordsRepository()
            for dedication in published.sorted(by: { $0.sortOrder < $1.sortOrder }) {
                if (try? await applications.application(id: dedication.applicationId)) == nil {
                    try await applications.create(
                        Self.application(for: dedication))
                }
                let draft = try await records.create(
                    DedicationContent(
                        typeId: dedication.typeId,
                        translations: dedication.translations,
                        isFeatured: dedication.isFeatured,
                        placements: dedication.placements,
                        schedule: PublicationSchedule(
                            startDate: dedication.startDate, endDate: dedication.endDate)
                    ),
                    id: dedication.id,
                    applicationId: dedication.applicationId
                )
                _ = try await records.publish(draft.reference)
            }
            try await authentication.signOut()
            return FirebasePublishedDedicationsRepository()
        }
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

        _ = try await signInAdministrator()
        let application = try makeApplication(isActive: false)
        let type = try makeDedicationType(title: "Memorial")
        let content = try makeContent()
        let types = FirebaseDedicationTypesRepository()
        let records = FirebaseDedicationRecordsRepository()
        // One expectation per write, so that a failure names the write that was refused.
        await #expect(throws: Never.self) { try await types.save(type) }
        await #expect(throws: Never.self) { try await applications.save(application) }
        await #expect(throws: Never.self) {
            _ = try await records.create(
                content, id: DedicationID("integration-dedication"),
                applicationId: application.id)
        }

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

    /// A new repository stands for the app opening again: only what Firebase keeps is left.
    @Test
    func returningAdministratorIsStillSignedIn() async throws {
        let authentication = try await authorizeAdministrator()
        let session = try await authentication.signIn(
            email: Self.adminEmail,
            password: Self.password
        )

        let reopened = FirebaseAuthenticationRepository()
        #expect(try await reopened.currentSession() == session)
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

    /// The two demonstration applications, from what the administrator writes to what each
    /// client app shows.
    @Test
    func whatTheAdministratorPublishesReachesTheClientApps() async throws {
        _ = try await signInAdministrator()
        let applications = FirebaseApplicationsRepository()
        let records = FirebaseDedicationRecordsRepository()
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        try await FirebaseDedicationTypesRepository().save(makeDedicationType(title: "Memorial"))
        let prayers = try makeDemoApplication(
            "demo-prayers", name: "Demo Prayers", languages: [english, hebrew])
        let community = try makeDemoApplication(
            "hebrew-community", name: "Hebrew Community", languages: [hebrew])
        try await applications.create(prayers)
        try await applications.create(community)
        let forPrayers = try await records.publish(
            try await records.create(
                makeContent(), id: DedicationID("for-prayers"), applicationId: prayers.id
            ).reference)
        let forCommunity = try await records.publish(
            try await records.create(
                makeHebrewContent(name: "שרה כהן"), id: DedicationID("for-community"),
                applicationId: community.id
            ).reference)

        let prayersInEnglish = try makeClient(prayers.id, language: english)
        let prayersInHebrew = try makeClient(prayers.id, language: hebrew)
        // A reader of English in an application that has only Hebrew.
        let communityClient = try makeClient(community.id, language: english)

        var shown = try await texts(of: prayersInEnglish)
        #expect(shown.map(\.name) == ["Example Person"])
        #expect(shown.map(\.typeTitle) == ["Memorial"])
        #expect(try await texts(of: prayersInHebrew).map(\.name) == ["ישראל ישראלי"])
        shown = try await texts(of: communityClient)
        #expect(shown.map(\.name) == ["שרה כהן"])
        #expect(shown.map(\.language) == [hebrew])

        // A saved draft is not shown until it is published.
        let edited = try await records.updateDraft(
            makeContent(name: "Edited Person"), of: forPrayers.reference)
        #expect(try await texts(of: prayersInEnglish).map(\.name) == ["Example Person"])
        _ = try await records.publish(edited.reference)
        #expect(try await texts(of: prayersInEnglish).map(\.name) == ["Edited Person"])

        _ = try await records.unpublish(forCommunity.reference)
        #expect(try await texts(of: communityClient).isEmpty)
        #expect(try await texts(of: prayersInEnglish).count == 1)
    }

    private func makeDemoApplication(
        _ id: String, name: String, languages: [LanguageIdentifier]
    ) throws -> Application {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return try Application(
            id: ApplicationID(id),
            name: name,
            bundleIdentifier: "com.example.\(id)",
            supportedLanguages: languages,
            defaultLanguage: languages[0],
            isActive: true,
            createdAt: date,
            updatedAt: date
        )
    }

    private func makeHebrewContent(name: String) throws -> DedicationContent {
        try DedicationContent(
            typeId: DedicationTypeID("memorial"),
            translations: [
                LanguageIdentifier("he"): DedicationTranslation(title: "לעילוי נשמת", name: name)
            ],
            isFeatured: false,
            placements: [.dedicationsScreen],
            schedule: .permanent
        )
    }

    /// A client app as it ships: DedicationsKit, which does not sign in.
    private func makeClient(
        _ applicationID: ApplicationID, language: LanguageIdentifier
    ) throws -> DedicationsClient {
        DedicationsClient(
            configuration: DedicationsConfiguration(
                projectID: Self.projectID,
                applicationID: applicationID,
                language: language,
                server: .emulator(host: "127.0.0.1", port: 8080),
                caching: .memory
            ))
    }

    /// Refreshes, and returns what the dedications screen shows.
    private func texts(of client: DedicationsClient) async throws -> [DedicationText] {
        try await client.refresh(force: true)
        let selection = await client.selection(for: .dedicationsScreen)
        return (selection.featured + selection.regular).map(\.text)
    }

    private func signInAdministrator() async throws -> FirebaseAuthenticationRepository {
        let authentication = try await authorizeAdministrator()
        _ = try await authentication.signIn(email: Self.adminEmail, password: Self.password)
        return authentication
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

    private func makeApplication(
        id: String = "integration-app",
        bundleIdentifier: String = "com.example.integration",
        isActive: Bool
    ) throws -> Application {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        return try Application(
            id: ApplicationID(id),
            name: "Integration App",
            bundleIdentifier: bundleIdentifier,
            supportedLanguages: [english, hebrew],
            defaultLanguage: english,
            isActive: isActive,
            createdAt: now,
            updatedAt: now
        )
    }

    private func makeDedicationType(
        id: String = "memorial",
        title: String
    ) throws -> DedicationType {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        return try DedicationType(
            id: DedicationTypeID(id),
            localizedTitles: [english: title, hebrew: "לעילוי נשמת"],
            sortOrder: 0,
            isActive: true
        )
    }

    private func makeContent(
        typeId: String = "memorial",
        name: String = "Example Person"
    ) throws -> DedicationContent {
        let english = try LanguageIdentifier("en")
        let hebrew = try LanguageIdentifier("he")
        return try DedicationContent(
            typeId: DedicationTypeID(typeId),
            translations: [
                english: try DedicationTranslation(title: "In memory", name: name),
                hebrew: try DedicationTranslation(title: "לעילוי נשמת", name: "ישראל ישראלי"),
            ],
            isFeatured: true,
            placements: [.splash, .dedicationsScreen],
            schedule: PublicationSchedule(
                startDate: Date(timeIntervalSince1970: 1_700_000_000.123456),
                endDate: nil
            )
        )
    }

    /// An application that can show the given public dedication.
    nonisolated private static func application(
        for dedication: PublishedDedication
    ) throws -> Application {
        let languages = dedication.translations.keys.sorted()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return try Application(
            id: dedication.applicationId,
            name: "Contract application",
            bundleIdentifier: "com.example.\(dedication.applicationId.value)",
            supportedLanguages: languages,
            defaultLanguage: languages[0],
            isActive: true,
            createdAt: date,
            updatedAt: date
        )
    }

    nonisolated private static func referenceCount(of typeId: String) async throws -> Int? {
        let snapshot = try await Firestore.firestore()
            .collection("dedicationTypes")
            .document(typeId)
            .getDocument(source: .server)
        return snapshot.data()?["referenceCount"] as? Int
    }

    /// Writes a position past the security rules, to set up what the app cannot.
    nonisolated private static func writeSortOrder(_ position: Int, at path: String) async throws {
        let body: [String: Any] = ["fields": ["sortOrder": ["integerValue": "\(position)"]]]
        try await request(
            "http://127.0.0.1:8080/v1/projects/\(projectID)/databases/(default)/documents/\(path)?updateMask.fieldPaths=sortOrder",
            method: "PATCH",
            body: JSONSerialization.data(withJSONObject: body)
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

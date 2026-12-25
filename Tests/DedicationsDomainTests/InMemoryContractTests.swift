import DedicationsDomain
import DedicationsRepositoryContracts
import DedicationsTestSupport
import Testing

@Test(.timeLimit(.minutes(1)), arguments: DedicationRecordsContract.allCases)
func inMemoryDedicationRecords(scenario: DedicationRecordsContract) async throws {
    try await scenario.verify { applications in
        try InMemoryDedicationRecordsRepository(
            applications: InMemoryApplicationsRepository(applications: applications)
        )
    }
}

@Test(.timeLimit(.minutes(1)), arguments: ApplicationsContract.allCases)
func inMemoryApplications(scenario: ApplicationsContract) async throws {
    try await scenario.verify { try InMemoryApplicationsRepository() }
}

@Test(.timeLimit(.minutes(1)), arguments: DedicationTypesContract.allCases)
func inMemoryDedicationTypes(scenario: DedicationTypesContract) async throws {
    try await scenario.verify { try InMemoryDedicationTypesRepository() }
}

@Test(.timeLimit(.minutes(1)), arguments: AuthenticationContract.allCases)
func inMemoryAuthentication(scenario: AuthenticationContract) async throws {
    try await scenario.verify { email, password in
        InMemoryAuthenticationRepository(
            expectedEmail: email,
            expectedPassword: password,
            signInSession: try AuthenticationSession(id: "admin", email: email)
        )
    }
}

@Test(arguments: PublishedDedicationsContract.allCases)
func inMemoryPublishedDedications(scenario: PublishedDedicationsContract) async throws {
    try await scenario.verify { InMemoryPublishedDedicationsRepository(dedications: $0) }
}

@Test(.timeLimit(.minutes(1)))
func cancellingAnObservationRemovesItsListener() async throws {
    let applicationId = try ApplicationID("observed")
    let repository = try InMemoryDedicationRecordsRepository(
        applications: InMemoryApplicationsRepository()
    )
    let observation = Task {
        for try await _ in await repository.recordChanges(applicationId: applicationId) {}
    }
    while await repository.observerCount == 0 {
        await Task.yield()
    }

    observation.cancel()
    _ = await observation.result
    while await repository.observerCount > 0 {
        await Task.yield()
    }
}

@Test
func revokingAccessIsReportedToObservers() async throws {
    let session = try AuthenticationSession(id: "admin", email: "admin@example.com")
    let repository = InMemoryAuthenticationRepository(currentSession: session)
    var states = await repository.authenticationStates().makeAsyncIterator()
    #expect(await states.next() == .signedIn(session))

    await repository.revokeAccess()

    #expect(await states.next() == .signedOut(reason: .notAuthorized))
    #expect(try await repository.currentSession() == nil)
}

@Test(.timeLimit(.minutes(1)))
func leavingTheIterationRemovesTheListener() async throws {
    let applicationId = try ApplicationID("observed")
    let repository = try InMemoryDedicationRecordsRepository(
        applications: InMemoryApplicationsRepository()
    )

    for try await _ in await repository.recordChanges(applicationId: applicationId) {
        break
    }

    while await repository.observerCount > 0 {
        await Task.yield()
    }
}

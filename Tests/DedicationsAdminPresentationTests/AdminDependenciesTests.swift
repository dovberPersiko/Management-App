import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Testing

@Test
func adminDependenciesAcceptInMemoryRepositories() async throws {
    let dependencies = AdminDependencies(
        applicationsRepository: try InMemoryApplicationsRepository(),
        dedicationsRepository: try InMemoryDedicationRecordsRepository(
            applications: InMemoryApplicationsRepository()
        ),
        dedicationTypesRepository: try InMemoryDedicationTypesRepository(),
        authenticationRepository: InMemoryAuthenticationRepository()
    )

    #expect(try await dependencies.applicationsRepository.applications().isEmpty)
    #expect(
        try await dependencies.dedicationsRepository.records(
            applicationId: ApplicationID("application")
        ).isEmpty)
    #expect(try await dependencies.dedicationTypesRepository.dedicationTypes().isEmpty)
    #expect(try await dependencies.authenticationRepository.currentSession() == nil)
}

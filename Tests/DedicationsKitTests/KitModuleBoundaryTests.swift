import DedicationsDomain
import DedicationsKit
import DedicationsTestSupport
import Testing

@Test
func kitDependenciesAcceptReplaceablePublicRepositories() async throws {
    let dependencies = DedicationsKitDependencies(
        publishedRepository: InMemoryPublishedDedicationsRepository(),
        cache: InMemoryDedicationsCache()
    )
    let applicationId = try ApplicationID("application")

    #expect(
        try await dependencies.publishedRepository.publishedDedications(
            applicationId: applicationId
        ).isEmpty
    )
    #expect(try await dependencies.cache.cachedDedications(applicationId: applicationId) == nil)
}

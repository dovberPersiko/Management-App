import DedicationsDomain
import DedicationsKit
import Foundation
import Testing

/// Reads the seeded Firestore emulator without signing in, as a client app does.
@Suite(
    .enabled(
        if: ProcessInfo.processInfo.environment["DEDICATIONS_RUN_REST_INTEGRATION_TESTS"] == "1"))
struct FirestoreRESTIntegrationTests {
    @Test
    func readsTheSeededApplications() async throws {
        let client = DedicationsClient(configuration: try configuration("demo-prayers"))

        let content = try #require(try await client.refresh())

        #expect(content.application.supportedLanguages.map(\.value) == ["en", "he"])
        #expect(content.types.count == 4)
        #expect(
            content.dedications.map(\.id.value).sorted() == [
                "memorial-example", "recovery-example",
            ])
        #expect(content.dedications.allSatisfy { !$0.typeTitles.isEmpty })
    }

    @Test
    func anUnknownApplicationHasNoContent() async throws {
        let client = DedicationsClient(configuration: try configuration("nothing-here"))

        #expect(try await client.refresh() == nil)
    }

    private func configuration(_ applicationID: String) throws -> DedicationsConfiguration {
        DedicationsConfiguration(
            projectID: "demo-dedications-local",
            applicationID: try ApplicationID(applicationID),
            server: .emulator(host: "127.0.0.1", port: 8080),
            caching: .memory
        )
    }
}

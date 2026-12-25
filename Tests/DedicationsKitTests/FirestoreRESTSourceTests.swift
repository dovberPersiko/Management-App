import DedicationsDomain
import Foundation
import Testing

@testable import DedicationsKit

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

struct FirestoreRESTSourceTests {
    @Test
    func readsEveryPageAndKeepsTheKeyOutOfThePath() async throws {
        let source = try makeSource { url in
            #expect(url.path.hasSuffix("/documents/publishedDedicationTypes"))
            #expect(url.query?.contains("key=public-key") == true)
            let isSecond = url.query?.contains("pageToken=next") == true
            return (200, page(type: isSecond ? "b" : "a", next: isSecond ? nil : "next"))
        }

        let types = try await source.types()

        #expect(types.map(\.id.value) == ["a", "b"])
        #expect(types.first?.localizedTitles[try LanguageIdentifier("he")] == "כותרת")
    }

    @Test
    func readsADedicationWithFractionalSecondsAndUnknownPlacements() async throws {
        let body = """
            {"documents": [\(dedication("known", placements: ["splash", "future"])),
                           \(dedication("unknown", placements: ["future"]))]}
            """
        let source = try makeSource { _ in (200, body) }

        let dedications = try await source.dedications(of: ApplicationID("app"))

        #expect(dedications.map(\.id.value) == ["known"])
        #expect(dedications.first?.placements == [.splash])
        #expect(dedications.first?.startDate == nil)
        let published = try #require(dedications.first?.publishedAt)
        #expect(abs(published.timeIntervalSince1970 - 1_767_225_600.123) < 0.001)
    }

    @Test
    func aMissingApplicationIsNotAnError() async throws {
        let source = try makeSource { _ in
            (404, #"{"error": {"code": 404, "status": "NOT_FOUND"}}"#)
        }

        #expect(try await source.application(ApplicationID("app")) == nil)
        #expect(try await source.catalogRevision() == "")
    }

    @Test
    func aDedicationInANewerFormatIsLeftOutAndTheOthersStay() async throws {
        let newer = """
            {"name": "x/newer", "fields": {"schemaVersion": {"integerValue": "3"},
             "place": {"geoPointValue": {"latitude": 1, "longitude": 2}}}}
            """
        let body = #"{"documents": [\#(newer), \#(dedication("known", placements: ["splash"]))]}"#
        let source = try makeSource { _ in (200, body) }

        #expect(
            try await source.dedications(of: ApplicationID("app")).map(\.id.value) == ["known"])
    }

    @Test(
        arguments: [
            (403, RepositoryError.forbidden), (429, .unavailable), (503, .unavailable),
            // Not Firestore's answer, so it does not mean that the application is gone.
            (404, .unavailable),
        ]
    )
    func mapsHTTPFailures(status: Int, expected: RepositoryError) async throws {
        let source = try makeSource { _ in (status, "{}") }

        await #expect(throws: expected) {
            try await source.application(ApplicationID("app"))
        }
    }

    @Test
    func aNewerSchemaIsRefused() async throws {
        let source = try makeSource { _ in
            (
                200,
                """
                {"name": "x/current", "fields": {"schemaVersion": {"integerValue": "3"},
                 "revision": {"timestampValue": "2026-01-01T00:00:00Z"}}}
                """
            )
        }

        await #expect {
            try await source.catalogRevision()
        } throws: { error in
            if case RepositoryError.invalidData = error { true } else { false }
        }
    }

    private func makeSource(
        _ respond: @escaping @Sendable (URL) -> (Int, String)
    ) throws -> FirestoreRESTSource {
        let configuration = DedicationsConfiguration(
            projectID: "demo",
            apiKey: "public-key",
            applicationID: try ApplicationID("app")
        )
        return FirestoreRESTSource(configuration: configuration) { request in
            let url = request.url ?? URL(filePath: "/")
            let (status, body) = respond(url)
            return (Data(body.utf8), status)
        }
    }
}

private func page(type: String, next: String?) -> String {
    let token = next.map { ", \"nextPageToken\": \"\($0)\"" } ?? ""
    return """
        {"documents": [{"name": "x/\(type)", "fields": {
            "schemaVersion": {"integerValue": "2"},
            "sortOrder": {"integerValue": "0"},
            "localizedTitles": {"mapValue": {"fields": {"he": {"stringValue": "כותרת"}}}}
        }}]\(token)}
        """
}

private func dedication(_ id: String, placements: [String]) -> String {
    let values = placements.map { "{\"stringValue\": \"\($0)\"}" }.joined(separator: ",")
    return """
        {"name": "x/\(id)", "fields": {
            "schemaVersion": {"integerValue": "2"},
            "typeId": {"stringValue": "memorial"},
            "translations": {"mapValue": {"fields": {"he": {"mapValue": {"fields": {
                "title": {"stringValue": "כותרת"}, "name": {"stringValue": "שם"}}}}}}},
            "isFeatured": {"booleanValue": true},
            "placements": {"arrayValue": {"values": [\(values)]}},
            "sortOrder": {"integerValue": "0"},
            "publishedAt": {"timestampValue": "2026-01-01T00:00:00.123456Z"}
        }}
        """
}

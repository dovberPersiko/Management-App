import DedicationsDomain
import DedicationsKit
import Foundation
import Testing

struct DedicationsClientTests {
    @Test
    func firstRefreshDownloadsEverythingAndTitlesTheDedications() async throws {
        let world = try await World()
        #expect(await world.client.content() == nil)

        let content = try await world.client.refresh()

        #expect(content?.dedications.map(\.id.value) == ["first"])
        #expect(content?.dedications.first?.typeTitles.values.first == "לעילוי נשמת")
        #expect(await world.client.content() == content)
    }

    @Test
    func anUnchangedRevisionDownloadsNoDedications() async throws {
        let world = try await World()
        try await world.client.refresh()

        try await world.client.refresh(force: true)

        let reads = await world.source.reads
        #expect(reads["application"] == 2)
        #expect(reads["dedications"] == 1)
        #expect(reads["types"] == 1)
    }

    @Test
    func aChangedCatalogRetitlesWithoutDownloadingDedications() async throws {
        let world = try await World()
        try await world.client.refresh()
        try await world.source.set(
            catalogRevision: "c2", types: [KitFixtures.type(title: "חדש")])

        let content = try await world.client.refresh(force: true)

        #expect(content?.dedications.first?.typeTitles.values.first == "חדש")
        #expect(await world.source.reads["dedications"] == 1)
    }

    @Test
    func cachedContentAppearsAtTheNextLaunchWithoutANetwork() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "kit-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let world = try await World(cache: FileDedicationsCache(directory: directory))
        let fetched = try await world.client.refresh()

        await world.source.fail(with: .unavailable)
        let relaunched = try world.makeClient(cache: FileDedicationsCache(directory: directory))

        #expect(await relaunched.content() == fetched)
        await #expect(throws: RepositoryError.unavailable) {
            try await relaunched.refresh()
        }
        #expect(await relaunched.content() == fetched)
    }

    @Test
    func aDamagedCacheFileIsReplacedByTheNextRefresh() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "kit-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: directory.appending(path: "app.v1.json"))
        let world = try await World(cache: FileDedicationsCache(directory: directory))

        #expect(await world.client.content() == nil)
        let fetched = try await world.client.refresh()

        let relaunched = try world.makeClient(cache: FileDedicationsCache(directory: directory))
        #expect(await relaunched.content() == fetched)
    }

    @Test
    func aDeactivatedApplicationIsClearedFromTheCache() async throws {
        let cache = MemoryDedicationsCache()
        let world = try await World(cache: cache)
        try await world.client.refresh()
        await world.source.set(application: nil)

        let content = try await world.client.refresh(force: true)

        #expect(content == nil)
        #expect(await cache.cachedContent(applicationId: try ApplicationID("app")) == nil)
    }

    @Test
    func anUnpublishedDedicationLeavesWithTheNextRefresh() async throws {
        let world = try await World()
        try await world.client.refresh()
        try await world.source.set(application: KitFixtures.application(revision: "a2"))
        await world.source.set(dedications: [])

        let content = try await world.client.refresh(force: true)

        #expect(content?.dedications.isEmpty == true)
    }

    @Test
    func simultaneousRefreshesReadOnce() async throws {
        let world = try await World()
        await world.source.hold()

        async let first = world.client.refresh(force: true)
        async let second = world.client.refresh(force: true)
        while await world.source.reads["application"] == nil {
            await Task.yield()
        }
        // Gives the second call time to join the first before it finishes.
        try await Task.sleep(for: .milliseconds(100))
        await world.source.release()
        _ = try await (first, second)

        #expect(await world.source.reads["application"] == 1)
    }

    @Test
    func aRecentRefreshIsNotRepeatedUnlessForced() async throws {
        let world = try await World()
        try await world.client.refresh()
        try await world.client.refresh()
        #expect(await world.source.reads["application"] == 1)

        try await world.client.refresh(force: true)
        #expect(await world.source.reads["application"] == 2)

        let eager = DedicationsClient(
            applicationID: try ApplicationID("app"), source: world.source,
            cache: MemoryDedicationsCache(), minimumRefreshInterval: .zero)
        try await eager.refresh()
        try await eager.refresh()
        #expect(await world.source.reads["application"] == 4)
    }

    @Test
    func observersReceiveTheCurrentContentAndThenChanges() async throws {
        let world = try await World()
        var updates = await world.client.updates().makeAsyncIterator()
        #expect(await updates.next() == .some(nil))

        let fetched = try await world.client.refresh()

        #expect(await updates.next() == .some(fetched))
    }

    /// An application with one type and one dedication.
    private struct World {
        let source = ScriptedContentSource()
        let client: DedicationsClient

        init(cache: any DedicationsCache = MemoryDedicationsCache()) async throws {
            try await source.set(application: KitFixtures.application(revision: "a1"))
            try await source.set(
                catalogRevision: "c1", types: [KitFixtures.type(title: "לעילוי נשמת")])
            try await source.set(dedications: [KitFixtures.dedication("first")])
            client = DedicationsClient(
                applicationID: try ApplicationID("app"), source: source, cache: cache)
        }

        func makeClient(cache: any DedicationsCache) throws -> DedicationsClient {
            DedicationsClient(
                applicationID: try ApplicationID("app"), source: source, cache: cache)
        }
    }
}

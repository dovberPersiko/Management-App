import DedicationsDomain
import Testing

@testable import DedicationsKit

@MainActor
struct DedicationsModelTests {
    @Test
    func loadsUntilTheFirstRefreshEnds() async throws {
        let source = ScriptedContentSource()
        try await source.set(application: KitFixtures.application(revision: "1"))
        try await source.set(dedications: [KitFixtures.dedication("first")])
        let model = try makeModel(source)
        #expect(model.isLoading)

        await model.refresh()

        #expect(!model.isLoading)
        #expect(model.selection.regular.map(\.id.value) == ["first"])
    }

    @Test
    func aFailedFirstRefreshEndsLoadingWithNothing() async throws {
        let source = ScriptedContentSource()
        await source.fail(with: .unavailable)
        let model = try makeModel(source)

        await model.refresh()

        #expect(!model.isLoading)
        #expect(model.selection.isEmpty)
    }

    @Test
    func anOpenScreenAsksAgainAfterTheInterval() async throws {
        let source = ScriptedContentSource()
        let clock = ManualClock(.now)
        let client = DedicationsClient(
            applicationID: try ApplicationID("app"),
            source: source,
            cache: MemoryDedicationsCache(),
            minimumRefreshInterval: .zero,
            language: nil,
            currentDate: { clock.now() },
            pause: { await clock.pause($0) }
        )
        let model = DedicationsModel(client: client, placement: .splash)
        let task = Task { await model.keepRefreshing() }

        await clock.finishPause()
        await clock.finishPause()
        // Cancelled only once the third refresh is done and waiting.
        await clock.waitForPause()
        task.cancel()
        await clock.finishPause()
        await task.value

        #expect(await source.reads["application"] == 3)
    }

    @Test
    func readsADedicationAsOneSentenceInItsDirection() throws {
        let hebrew = try LanguageIdentifier("he")
        let text = try #require(
            DedicationText(
                entries: [hebrew: ("לעילוי נשמת", "שם", "פרטים")],
                typeTitles: [:],
                requested: hebrew,
                default: hebrew,
                presentation: .standard
            ))

        #expect(text.spokenSentence == "לעילוי נשמת, שם, פרטים")
        #expect(text.isRightToLeft)
    }

    private func makeModel(_ source: ScriptedContentSource) throws -> DedicationsModel {
        DedicationsModel(
            client: DedicationsClient(
                applicationID: try ApplicationID("app"),
                source: source,
                cache: MemoryDedicationsCache(),
                language: try LanguageIdentifier("he")
            ),
            placement: .dedicationsScreen
        )
    }
}

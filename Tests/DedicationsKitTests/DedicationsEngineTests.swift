import DedicationsDomain
import Foundation
import Testing

@testable import DedicationsKit

struct DedicationsEngineTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    @Test
    func showsFromTheStartUpToButNotAtTheEnd() throws {
        let start = now
        let end = now.addingTimeInterval(60)
        let content = try content([dedication("timed", start: start, end: end)])
        let millisecond = 0.001

        #expect(select(content, at: start.addingTimeInterval(-millisecond)).isEmpty)
        #expect(select(content, at: start.addingTimeInterval(-millisecond)).nextChange == start)
        #expect(!select(content, at: start).isEmpty)
        #expect(select(content, at: start).nextChange == end)
        #expect(!select(content, at: end.addingTimeInterval(-millisecond)).isEmpty)
        #expect(select(content, at: end).isEmpty)
        #expect(select(content, at: end).nextChange == nil)
    }

    @Test
    func keepsOnlyTheRequestedPlacement() throws {
        let content = try content([
            dedication("splash", placements: [.splash]),
            dedication("list", placements: [.dedicationsScreen]),
        ])

        #expect(select(content).regular.map(\.id.value) == ["list"])
    }

    @Test
    func ordersByPositionAndThenIdentifierWhateverTheInputOrder() throws {
        let items = try [
            dedication("b", order: 5), dedication("a", order: 5), dedication("z", order: 1),
        ]

        let forwards = select(try content(items))
        let backwards = select(try content(items.reversed()))

        #expect(forwards.regular.map(\.id.value) == ["z", "a", "b"])
        #expect(forwards == backwards)
    }

    @Test
    func featuredOnesOverTheLimitJoinTheOthersInOrder() throws {
        let content = try content(
            [
                dedication("first", order: 0, featured: true),
                dedication("middle", order: 1),
                dedication("second", order: 2, featured: true),
                dedication("third", order: 3, featured: true),
            ],
            presentation: PresentationSettings(
                showsTypeTitle: true, showsDescription: true, featuredLimit: 2)
        )

        let selection = select(content)

        #expect(selection.featured.map(\.id.value) == ["first", "second"])
        #expect(selection.regular.map(\.id.value) == ["middle", "third"])
    }

    @Test
    func followsTheFallbackAndHidesWhatHasNoText() throws {
        let content = try content([
            dedication("both", languages: ["he", "en"]),
            dedication("english", languages: ["en"]),
        ])

        let hebrewReader = select(content, language: "he-IL")
        let englishReader = select(content, language: "en")
        let frenchReader = select(content, language: "fr")

        #expect(hebrewReader.regular.map(\.text.language.value) == ["he"])
        #expect(englishReader.regular.map(\.text.language.value) == ["en", "en"])
        #expect(frenchReader.regular.map(\.id.value) == ["both"])
    }

    @Test
    func aMissingTypeOnlyLosesItsLabel() throws {
        let content = try content([dedication("orphan", type: "unknown")])

        let shown = try #require(select(content).regular.first)

        #expect(shown.text.typeTitle == nil)
        #expect(shown.text.name == "שם")
    }

    @Test
    func aTypeWithoutATitleInTheLanguageOfTheTextHasNoLabel() throws {
        let content = try content([dedication("english", languages: ["en"])])

        let shown = try #require(select(content, language: "en").regular.first)

        #expect(shown.text.typeTitle == nil)
    }

    @Test(
        arguments: [
            (["fr-FR", "en-GB", "he"], "en-GB"), (["he-IL"], "he-IL"), (["fr"], "he"), ([], "he"),
        ] as [([String], String)]
    )
    func usesTheFirstDeviceLanguageTheApplicationSupports(
        preferred: [String], expected: String
    ) throws {
        let application = try content([]).application

        #expect(
            DedicationsClient.language(for: preferred, in: application).value == expected)
    }

    @Test
    func followsThePresentationSettings() throws {
        let shown = try #require(select(try content([dedication("one")])).regular.first)
        let hidden = try #require(
            select(
                try content(
                    [dedication("one")],
                    presentation: PresentationSettings(
                        showsTypeTitle: false, showsDescription: false, featuredLimit: nil))
            ).regular.first)

        #expect(shown.text.typeTitle == "לעילוי נשמת")
        #expect(shown.text.details == "פרטים")
        #expect(hidden.text.typeTitle == nil)
        #expect(hidden.text.details == nil)
    }

    @Test
    func theClientSelectsFromItsCacheForItsLanguage() async throws {
        let cache = MemoryDedicationsCache()
        let applicationID = try ApplicationID("app")
        try await cache.store(
            content([dedication("both", languages: ["he", "en"])]), applicationId: applicationID)
        let client = DedicationsClient(
            applicationID: applicationID,
            source: ScriptedContentSource(),
            cache: cache,
            language: try LanguageIdentifier("en")
        )

        let selection = await client.selection(for: .dedicationsScreen, at: now)

        #expect(selection.regular.map(\.text.language.value) == ["en"])
    }

    @Test
    func anOpenScreenFollowsStartsAndEnds() async throws {
        let cache = MemoryDedicationsCache()
        let applicationID = try ApplicationID("app")
        let start = now.addingTimeInterval(7200)
        let end = start.addingTimeInterval(60)
        try await cache.store(
            content([dedication("timed", start: start, end: end)]), applicationId: applicationID)
        let clock = ManualClock(now)
        let client = DedicationsClient(
            applicationID: applicationID,
            source: ScriptedContentSource(),
            cache: cache,
            minimumRefreshInterval: .zero,
            language: try LanguageIdentifier("he"),
            currentDate: { clock.now() },
            pause: { try await clock.pause($0) }
        )
        let selections = await client.selections(for: .dedicationsScreen)
        var seen: [Bool] = []

        // Without waiting for each in turn, the newest alone is kept.
        for await selection in selections {
            seen.append(selection.isEmpty)
            if selection.nextChange == nil {
                break
            }
        }

        #expect(seen.last == true)
        #expect(clock.now() >= end)
        #expect(clock.now() < end.addingTimeInterval(1))
    }

    @Test(
        arguments: [
            // Spring forward and fall back, 2026. The hours are those on the wall clock.
            ("Asia/Jerusalem", 3, 27, 1, 3, 1.0),
            ("Asia/Jerusalem", 10, 25, 0, 3, 4.0),
            ("America/New_York", 3, 8, 1, 3, 1.0),
            ("America/New_York", 11, 1, 0, 3, 4.0),
        ]
    )
    func boundariesHoldAcrossDaylightSavingChanges(
        zone: String, month: Int, day: Int, startHour: Int, endHour: Int, hours: Double
    ) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        let start = try #require(
            calendar.date(
                from: DateComponents(year: 2026, month: month, day: day, hour: startHour)))
        let end = try #require(
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: endHour)))
        let content = try content([dedication("timed", start: start, end: end)])

        #expect(end.timeIntervalSince(start) == hours * 3600)
        #expect(select(content, at: start.addingTimeInterval(-0.001)).isEmpty)
        #expect(!select(content, at: start).isEmpty)
        #expect(!select(content, at: end.addingTimeInterval(-0.001)).isEmpty)
        #expect(select(content, at: end).isEmpty)
    }

    private func select(
        _ content: PublishedContent,
        language: String = "he",
        at date: Date? = nil
    ) -> DedicationSelection {
        guard let language = try? LanguageIdentifier(language) else {
            return .empty
        }
        return DedicationsEngine.selection(
            from: content, placement: .dedicationsScreen, language: language, at: date ?? now)
    }

    private func content(
        _ dedications: [PublishedDedication],
        presentation: PresentationSettings = .standard
    ) throws -> PublishedContent {
        let hebrew = try LanguageIdentifier("he")
        return try PublishedContent(
            application: PublishedApplication(
                supportedLanguages: [hebrew, try LanguageIdentifier("en")],
                defaultLanguage: hebrew,
                presentation: presentation,
                revision: "1"
            ),
            catalogRevision: "1",
            types: [KitFixtures.type(title: "לעילוי נשמת")],
            dedications: dedications
        )
    }

    private func dedication(
        _ id: String,
        order: Int = 0,
        type: String = "memorial",
        languages: [String] = ["he"],
        featured: Bool = false,
        placements: Set<DedicationPlacement> = [.dedicationsScreen],
        start: Date? = nil,
        end: Date? = nil
    ) throws -> PublishedDedication {
        var translations: [LanguageIdentifier: DedicationTranslation] = [:]
        for language in languages {
            translations[try LanguageIdentifier(language)] = try DedicationTranslation(
                title: "כותרת", name: "שם", description: "פרטים")
        }
        return try PublishedDedication(
            id: DedicationID(id),
            applicationId: ApplicationID("app"),
            typeId: DedicationTypeID(type),
            typeTitles: [:],
            translations: translations,
            isFeatured: featured,
            placements: placements,
            startDate: start,
            endDate: end,
            sortOrder: order,
            publishedAt: now
        )
    }
}

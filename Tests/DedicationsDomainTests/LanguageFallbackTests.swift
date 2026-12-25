import DedicationsDomain
import Testing

struct LanguageFallbackTests {
    @Test(
        arguments: [
            (requested: "en-US", available: ["en-US", "en", "he"], expected: "en-US"),
            (requested: "en-US", available: ["en", "he"], expected: "en"),
            (requested: "fr", available: ["en", "he"], expected: "he"),
            (requested: "fr", available: ["en"], expected: nil),
            (requested: "zh-Hant-TW", available: ["zh", "zh-Hant"], expected: "zh-Hant"),
        ] as [(requested: String, available: [String], expected: String?)]
    )
    func followsRequestedThenBaseThenDefault(
        requested: String,
        available: [String],
        expected: String?
    ) throws {
        let shown = LanguageFallback.language(
            requested: try LanguageIdentifier(requested),
            default: try LanguageIdentifier("he"),
            available: try available.map { try LanguageIdentifier($0) }
        )
        #expect(shown?.value == expected)
    }
}

import DedicationsDomain
import Foundation
import Testing

/// Test data for the contract scenarios. Identifiers are unique per call, so that scenarios can
/// run against one shared backend such as an emulator.
enum ContractFixtures {
    static let typeId = "memorial"

    static func uniqueIdentifier(_ prefix: String) -> String {
        "\(prefix)-\(UUID().uuidString.lowercased().prefix(8))"
    }

    static func application(languages: [String]) throws -> Application {
        let identifiers = try languages.map { try LanguageIdentifier($0) }
        let id = uniqueIdentifier("contract-app")
        return try Application(
            id: ApplicationID(id),
            name: "Contract application",
            bundleIdentifier: "com.example.\(id)",
            supportedLanguages: identifiers,
            defaultLanguage: identifiers[0],
            isActive: true,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    static func translations(
        _ languages: [String],
        name: String = "Example Person"
    ) throws -> [LanguageIdentifier: DedicationTranslation] {
        var translations: [LanguageIdentifier: DedicationTranslation] = [:]
        for language in languages {
            translations[try LanguageIdentifier(language)] = try DedicationTranslation(
                title: "In memory of",
                name: name
            )
        }
        return translations
    }

    static func content(
        _ languages: [String] = ["he"],
        name: String = "Example Person"
    ) throws -> DedicationContent {
        try DedicationContent(
            typeId: DedicationTypeID(typeId),
            translations: translations(languages, name: name),
            isFeatured: false,
            placements: [.splash],
            schedule: .permanent
        )
    }

    /// Reads a stream of snapshots until one satisfies `condition`.
    static func snapshot<Value>(
        from iterator: inout AsyncThrowingStream<Value, any Error>.Iterator,
        where condition: (Value) -> Bool
    ) async throws -> Value {
        while let value = try await iterator.next() {
            if condition(value) {
                return value
            }
        }
        return try #require(nil as Value?, "The observation ended early.")
    }
}

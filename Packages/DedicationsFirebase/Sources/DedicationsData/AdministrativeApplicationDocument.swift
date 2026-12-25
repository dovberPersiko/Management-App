import DedicationsDomain
import Foundation

/// Firestore fields stored at `apps/{appId}`.
public struct AdministrativeApplicationDocument: Codable, Equatable, Sendable {
    /// Administrator-facing application name.
    public let name: String
    /// Exact Apple bundle identifier.
    public let bundleIdentifier: String
    /// Ordered normalized BCP 47 language identifiers.
    public let supportedLanguages: [String]
    /// Normalized default BCP 47 language identifier.
    public let defaultLanguage: String
    /// Whether the application may have a public projection.
    public let isActive: Bool
    /// Precomputed number of active dedications.
    public let activeDedicationCount: Int
    /// Precomputed number of featured dedications.
    public let featuredDedicationCount: Int
    /// Resolved creation server timestamp.
    public let createdAt: Date
    /// Resolved modification server timestamp.
    public let updatedAt: Date

    /// Creates an administrative document from a domain application.
    public init(
        application: Application,
        activeDedicationCount: Int = 0,
        featuredDedicationCount: Int = 0
    ) {
        self.name = application.name
        self.bundleIdentifier = application.bundleIdentifier
        self.supportedLanguages = application.supportedLanguages.map(\.value)
        self.defaultLanguage = application.defaultLanguage.value
        self.isActive = application.isActive
        self.activeDedicationCount = activeDedicationCount
        self.featuredDedicationCount = featuredDedicationCount
        self.createdAt = application.createdAt
        self.updatedAt = application.updatedAt
    }

    /// Converts the document and its path-derived ID into a domain application.
    public func domainValue(id: ApplicationID) throws -> Application {
        try Application(
            id: id,
            name: name,
            bundleIdentifier: bundleIdentifier,
            supportedLanguages: try supportedLanguages.map(LanguageIdentifier.init),
            defaultLanguage: try LanguageIdentifier(defaultLanguage),
            isActive: isActive,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// Converts the document and its path-derived ID into a list summary.
    public func summaryValue(id: ApplicationID) throws -> ApplicationSummary {
        try ApplicationSummary(
            application: domainValue(id: id),
            activeDedicationCount: activeDedicationCount,
            featuredDedicationCount: featuredDedicationCount
        )
    }
}

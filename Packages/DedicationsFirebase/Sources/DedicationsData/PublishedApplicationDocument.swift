import DedicationsDomain
import Foundation

/// Public fields stored at `publishedApps/{appId}`.
public struct PublishedApplicationDocument: Codable, Equatable, Sendable {
    /// Published document contract version.
    public let schemaVersion: Int
    /// Ordered normalized BCP 47 language identifiers.
    public let supportedLanguages: [String]
    /// Normalized fallback BCP 47 language identifier.
    public let defaultLanguage: String
    /// How consumer apps show dedications.
    public let presentation: PresentationSettings
    /// Changes with every write to the application's public data.
    public let revision: Date

    /// Creates a public projection from an active application.
    public init(application: Application, revision: Date) throws {
        guard application.isActive else {
            throw FirestoreSchemaError.inactiveContent
        }
        self.schemaVersion = FirestoreSchema.publishedVersion
        self.supportedLanguages = application.supportedLanguages.map(\.value)
        self.defaultLanguage = application.defaultLanguage.value
        self.presentation = application.presentation
        self.revision = revision
    }

    /// Verifies that this public projection is supported by the current SDK.
    public func validateSchemaVersion() throws {
        guard schemaVersion == FirestoreSchema.publishedVersion else {
            throw FirestoreSchemaError.unsupportedPublishedSchemaVersion(schemaVersion)
        }
    }
}

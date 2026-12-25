import Foundation

/// A violation of an invariant enforced by the domain models.
public enum DomainValidationError: Error, Equatable, Sendable {
    /// A stable identifier contains unsupported characters or is empty.
    case invalidIdentifier(field: String, value: String)
    /// A required text value is empty or contains only whitespace.
    case emptyValue(field: String)
    /// A text value exceeds the backend-supported character limit.
    case valueTooLong(field: String, maximum: Int, actual: Int)
    /// An application bundle identifier is not a valid reverse-DNS identifier.
    case invalidBundleIdentifier(String)
    /// A language identifier is not a well-formed BCP 47 tag.
    case invalidLanguageIdentifier(String)
    /// An application has no supported languages.
    case supportedLanguagesEmpty
    /// A language-keyed collection exceeds the backend-supported limit.
    case tooManyLanguages(field: String, maximum: Int, actual: Int)
    /// The same normalized language appears more than once.
    case duplicateLanguage(LanguageIdentifier)
    /// An application's default language is absent from its supported languages.
    case defaultLanguageNotSupported(LanguageIdentifier)
    /// The update timestamp is earlier than the creation timestamp.
    case invalidAuditDates(createdAt: Date, updatedAt: Date)
    /// A bounded dedication schedule does not end after it starts.
    case invalidSchedule(startDate: Date, endDate: Date)
    /// A dedication has no display placement.
    case placementsEmpty
    /// A sort order is negative.
    case negativeSortOrder(Int)
    /// A precomputed count is negative.
    case negativeCount(field: String, value: Int)
    /// A dedication has no translations.
    case translationsEmpty
    /// A dedication type has no localized titles.
    case localizedTitlesEmpty
    /// Required languages are absent from a dedication or dedication type.
    case missingTranslations([LanguageIdentifier])
    /// A dedication belongs to a different application.
    case applicationMismatch(expected: ApplicationID, actual: ApplicationID)
    /// A dedication cannot move between these publication states.
    case forbiddenStatusTransition(from: PublicationStatus, to: PublicationStatus)
    /// A published or unpublished record has no published version.
    case publishedVersionMissing(PublicationStatus)
    /// A soft-deleted dedication cannot be changed before it is restored.
    case dedicationDeleted
    /// Only a soft-deleted dedication can be restored.
    case dedicationNotDeleted
    /// A featured limit is outside the supported range.
    case invalidFeaturedLimit(Int)
}

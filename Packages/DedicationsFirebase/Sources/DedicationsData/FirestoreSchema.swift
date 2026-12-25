/// Constants shared by Firestore document serializers.
public enum FirestoreSchema {
    /// The current version of every published document projection.
    public static let publishedVersion = 1
}

/// A Firestore document cannot be represented safely by the current schema.
public enum FirestoreSchemaError: Error, Equatable, Sendable {
    /// Published content uses an unsupported schema version.
    case unsupportedPublishedSchemaVersion(Int)
    /// Inactive administrative content cannot be projected publicly.
    case inactiveContent
    /// A dedication was projected with the wrong dynamic type document.
    case dedicationTypeMismatch(expected: String, actual: String)
    /// Two differently cased keys normalize to the same language identifier.
    case duplicateLanguage(String)
}

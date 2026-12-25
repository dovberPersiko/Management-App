/// A domain resource accessed through a repository.
public enum RepositoryResource: String, Equatable, Sendable {
    /// An application record.
    case application
    /// A bundle identifier, which only one application may use.
    case bundleIdentifier
    /// A dedication record.
    case dedication
    /// A dedication type record.
    case dedicationType
}

/// A backend-independent repository failure.
public enum RepositoryError: Error, Equatable, Sendable {
    /// A requested resource does not exist.
    case notFound(resource: RepositoryResource, id: String)
    /// A write conflicts with existing data or state.
    case conflict(resource: RepositoryResource, id: String)
    /// The caller is not authenticated.
    case unauthorized
    /// The caller is authenticated but lacks permission.
    case forbidden
    /// The backing service is temporarily unavailable.
    case unavailable
    /// Stored or received data cannot be represented by the domain.
    case invalidData(reason: String)
    /// An operation failed for a backend-independent reason.
    case operationFailed(reason: String)
}

/// A backend-independent authentication failure.
public enum AuthenticationError: Error, Equatable, Sendable {
    /// The supplied credentials are incorrect.
    case invalidCredentials
    /// The account is disabled.
    case accountDisabled
    /// The authenticated account is not an active administrator.
    case notAuthorized
    /// Authentication is required for the requested operation.
    case unauthenticated
    /// The persisted session is invalid or expired and requires a new login.
    case sessionExpired
    /// The authentication service is temporarily unavailable.
    case unavailable
    /// Authentication failed for a backend-independent reason.
    case operationFailed(reason: String)
}

/// A backend-independent cache failure.
public enum DedicationsCacheError: Error, Equatable, Sendable {
    /// Cached data could not be read.
    case readFailed(reason: String)
    /// Cached data could not be written.
    case writeFailed(reason: String)
    /// Cached data exists but is invalid.
    case corruptedData
}

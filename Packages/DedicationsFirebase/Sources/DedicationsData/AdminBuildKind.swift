/// The build configuration of the administration application.
public enum AdminBuildKind: Sendable {
    /// Local development builds.
    case debug
    /// Builds that run against the staging Firebase project.
    case staging
    /// Builds that run against the production Firebase project.
    case production
}

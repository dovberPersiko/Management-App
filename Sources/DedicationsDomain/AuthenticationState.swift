/// Whether an administrator is signed in.
public enum AuthenticationState: Equatable, Sendable {
    /// An authorized administrator is signed in.
    case signedIn(AuthenticationSession)
    /// Nobody is signed in. `reason` is set when the session ended without a sign-out, for
    /// example `notAuthorized` after administrator access is revoked.
    case signedOut(reason: AuthenticationError?)
}

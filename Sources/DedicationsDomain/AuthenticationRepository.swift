/// Authentication operations required by the administration presentation layer.
public protocol AuthenticationRepository: Sendable {
    /// Returns the current authenticated session, if one exists.
    func currentSession() async throws -> AuthenticationSession?

    /// Authenticates an administrator with an email address and password.
    func signIn(email: String, password: String) async throws -> AuthenticationSession

    /// Ends the current authenticated session.
    func signOut() async throws
}

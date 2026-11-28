/// A validation failure in administrator login input.
public enum AuthenticationInputError: Error, Equatable, Sendable {
    /// No email address was entered.
    case emailRequired
    /// The entered email address is malformed.
    case invalidEmail
    /// No password was entered.
    case passwordRequired
}

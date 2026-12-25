import DedicationsDomain
import Testing

/// The behavior every `AuthenticationStateObserving` repository must have.
///
/// The factory returns a signed-out repository in which the given account is an active
/// administrator.
public enum AuthenticationContract: String, CaseIterable, Sendable {
    case signsInAndOut
    case refusesWrongPassword
    case emitsStates

    /// Creates the repository under test.
    public typealias MakeRepository =
        @Sendable (_ email: String, _ password: String) async throws
        -> any AuthenticationStateObserving

    /// Runs this scenario and records an issue for every broken expectation.
    public func verify(_ makeRepository: MakeRepository) async throws {
        let email = "\(ContractFixtures.uniqueIdentifier("admin"))@example.com"
        let password = ContractFixtures.uniqueIdentifier("password")
        let repository = try await makeRepository(email, password)

        switch self {
        case .signsInAndOut:
            let session = try await repository.signIn(email: email, password: password)
            #expect(session.email == email)
            #expect(try await repository.currentSession() == session)
            try await repository.signOut()
            #expect(try await repository.currentSession() == nil)

        case .refusesWrongPassword:
            await #expect(throws: AuthenticationError.invalidCredentials) {
                try await repository.signIn(email: email, password: password + "-wrong")
            }
            #expect(try await repository.currentSession() == nil)

        case .emitsStates:
            var states = await repository.authenticationStates().makeAsyncIterator()
            #expect(await states.next() == .signedOut(reason: nil))
            let session = try await repository.signIn(email: email, password: password)
            #expect(await states.next() == .signedIn(session))
            try await repository.signOut()
            #expect(await states.next() == .signedOut(reason: nil))
        }
    }
}

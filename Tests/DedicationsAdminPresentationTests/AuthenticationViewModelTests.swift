import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Testing

@MainActor
struct AuthenticationViewModelTests {
    @Test
    func restoresAuthorizedSession() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(currentSession: session)
        let viewModel = AuthenticationViewModel(repository: repository)

        await viewModel.restoreSession()

        #expect(viewModel.session == session)
        #expect(viewModel.errorMessage == nil)
        #expect(!viewModel.isRestoring)
    }

    @Test
    func signsInAuthorizedAdministratorAndClearsPassword() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(
            expectedEmail: "admin@example.com",
            expectedPassword: "correct-password",
            signInSession: session
        )
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.email = " admin@example.com "
        viewModel.password = "correct-password"

        await viewModel.signIn()

        #expect(viewModel.session == session)
        #expect(viewModel.password.isEmpty)
        #expect(viewModel.errorMessage == nil)
    }

    @Test
    func rejectsAuthenticatedNonAdministrator() async {
        let repository = InMemoryAuthenticationRepository(signInError: .notAuthorized)
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.email = "user@example.com"
        viewModel.password = "password"

        await viewModel.signIn()

        #expect(viewModel.session == nil)
        #expect(
            viewModel.errorMessage == "This account is not authorized to administer dedications.")
        #expect(viewModel.password.isEmpty)
    }

    @Test
    func handlesExpiredRestoredSession() async {
        let repository = InMemoryAuthenticationRepository(currentSessionError: .sessionExpired)
        let viewModel = AuthenticationViewModel(repository: repository)

        await viewModel.restoreSession()

        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == "Your session expired. Sign in again.")
    }

    @Test
    func signsOutAndClearsLocalState() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(currentSession: session)
        let viewModel = AuthenticationViewModel(repository: repository)
        await viewModel.restoreSession()

        await viewModel.signOut()

        #expect(viewModel.session == nil)
        #expect(try await repository.currentSession() == nil)
    }

    @Test
    func preservesSessionAndReportsSignOutFailure() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(
            currentSession: session,
            signOutError: .unavailable
        )
        let viewModel = AuthenticationViewModel(repository: repository)
        await viewModel.restoreSession()

        await viewModel.signOut()

        #expect(viewModel.session == session)
        #expect(viewModel.errorMessage == "Authentication is temporarily unavailable. Try again.")
    }

    private func makeSession() throws -> AuthenticationSession {
        try AuthenticationSession(
            id: "admin-user",
            email: "admin@example.com",
            displayName: "Administrator"
        )
    }
}

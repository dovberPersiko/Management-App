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
    func restoringWithoutAConnectionCanBeRetried() async throws {
        let session = try makeSession()
        let repository = FlakyAuthenticationRepository(session: session)
        let viewModel = AuthenticationViewModel(repository: repository)

        await viewModel.restoreSession()

        #expect(viewModel.isRestoreOffline)
        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == nil)

        await viewModel.restoreSession()

        #expect(!viewModel.isRestoreOffline)
        #expect(viewModel.session == session)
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
    func validatesRequiredEmailBeforeSigningIn() async {
        let repository = InMemoryAuthenticationRepository(signInError: .unavailable)
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.password = "password"

        await viewModel.signIn()

        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == "Enter your email address.")
        #expect(viewModel.password == "password")
    }

    @Test
    func validatesEmailFormatBeforeSigningIn() async {
        let repository = InMemoryAuthenticationRepository(signInError: .unavailable)
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.email = "not-an-email"
        viewModel.password = "password"

        await viewModel.signIn()

        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == "Enter a valid email address.")
        #expect(viewModel.password == "password")
    }

    @Test
    func validatesRequiredPasswordBeforeSigningIn() async {
        let repository = InMemoryAuthenticationRepository(signInError: .unavailable)
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.email = "admin@example.com"

        await viewModel.signIn()

        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == "Enter your password.")
    }

    @Test
    func reportsInvalidCredentialsAndClearsPassword() async {
        let repository = InMemoryAuthenticationRepository(signInError: .invalidCredentials)
        let viewModel = AuthenticationViewModel(repository: repository)
        viewModel.email = "admin@example.com"
        viewModel.password = "wrong-password"

        await viewModel.signIn()

        #expect(viewModel.session == nil)
        #expect(viewModel.errorMessage == "The email or password is incorrect.")
        #expect(viewModel.password.isEmpty)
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
    func restoresSessionInANewViewModelAfterSuccessfulSignIn() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(
            expectedEmail: "admin@example.com",
            expectedPassword: "correct-password",
            signInSession: session
        )
        let signingInViewModel = AuthenticationViewModel(repository: repository)
        signingInViewModel.email = "admin@example.com"
        signingInViewModel.password = "correct-password"
        await signingInViewModel.signIn()

        let restoredViewModel = AuthenticationViewModel(repository: repository)
        await restoredViewModel.restoreSession()

        #expect(restoredViewModel.session == session)
        #expect(restoredViewModel.errorMessage == nil)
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

    @Test
    func returnsToSignInWhenAccessIsRevoked() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(currentSession: session)
        let viewModel = AuthenticationViewModel(repository: repository)
        await viewModel.restoreSession()
        let observation = Task { await viewModel.observeAuthenticationState() }
        defer { observation.cancel() }

        await repository.revokeAccess()
        try await waitUntil { viewModel.session == nil }

        let message = "This account is not authorized to administer dedications."
        #expect(viewModel.errorMessage == message)
    }

    @Test
    func followsSignInMadeOutsideTheViewModel() async throws {
        let session = try makeSession()
        let repository = InMemoryAuthenticationRepository(
            expectedEmail: "admin@example.com",
            expectedPassword: "correct-password",
            signInSession: session
        )
        let viewModel = AuthenticationViewModel(repository: repository)
        let observation = Task { await viewModel.observeAuthenticationState() }
        defer { observation.cancel() }

        _ = try await repository.signIn(email: "admin@example.com", password: "correct-password")
        try await waitUntil { viewModel.session == session }

        #expect(viewModel.errorMessage == nil)
    }

    /// Waits for an observed change to arrive, for at most five seconds.
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            try #require(ContinuousClock.now < deadline, "The change did not arrive.")
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func makeSession() throws -> AuthenticationSession {
        try AuthenticationSession(
            id: "admin-user",
            email: "admin@example.com",
            displayName: "Administrator"
        )
    }
}

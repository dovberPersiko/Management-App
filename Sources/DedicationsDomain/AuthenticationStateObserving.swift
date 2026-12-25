/// Authentication that reports changes while the app is open.
public protocol AuthenticationStateObserving: AuthenticationRepository {
    /// Emits the current state and then every change.
    /// Ending the iteration stops the observation.
    func authenticationStates() async -> AsyncStream<AuthenticationState>
}

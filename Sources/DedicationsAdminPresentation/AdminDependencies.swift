import DedicationsDomain

/// Explicit dependencies required by the administration presentation layer.
public struct AdminDependencies: Sendable {
    /// Administrative application storage.
    public let applicationsRepository: any ApplicationsRepository
    /// Administrative dedication storage.
    public let dedicationsRepository: any DedicationsRepository
    /// Administrative dedication-type storage.
    public let dedicationTypesRepository: any DedicationTypesRepository
    /// Administrator authentication.
    public let authenticationRepository: any AuthenticationStateObserving

    /// Creates a dependency container from replaceable repository implementations.
    public init(
        applicationsRepository: any ApplicationsRepository,
        dedicationsRepository: any DedicationsRepository,
        dedicationTypesRepository: any DedicationTypesRepository,
        authenticationRepository: any AuthenticationStateObserving
    ) {
        self.applicationsRepository = applicationsRepository
        self.dedicationsRepository = dedicationsRepository
        self.dedicationTypesRepository = dedicationTypesRepository
        self.authenticationRepository = authenticationRepository
    }
}

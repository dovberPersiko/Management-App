import DedicationsDomain
import Observation

/// Loads the counts shown on the dashboard.
@MainActor
@Observable
public final class DashboardViewModel {
    /// The dashboard's loading and presentation state.
    public enum State: Equatable {
        case loading
        case empty
        case content(DashboardSummary)
        case offline
        case failure(String)
    }

    /// The current loading or content state.
    public private(set) var state: State

    private let applications: any ApplicationsRepository
    private let types: any DedicationTypesRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a dashboard model.
    public init(
        applications: any ApplicationsRepository,
        types: any DedicationTypesRepository,
        initialState: State = .loading,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.applications = applications
        self.types = types
        state = initialState
        self.errorMessageProvider = errorMessageProvider
    }

    /// Reads the current counts. Counts that are already shown stay while they are refreshed.
    public func load() async {
        if case .content = state {
        } else {
            state = .loading
        }
        do {
            let summaries = try await applications.applicationSummaries()
            let dedicationTypes = try await types.dedicationTypes()
            if summaries.isEmpty, dedicationTypes.isEmpty {
                state = .empty
            } else {
                state = .content(
                    DashboardSummary(applications: summaries, types: dedicationTypes))
            }
        } catch is CancellationError {
            return
        } catch RepositoryError.unavailable {
            state = .offline
        } catch {
            state = .failure(errorMessageProvider(error))
        }
    }
}

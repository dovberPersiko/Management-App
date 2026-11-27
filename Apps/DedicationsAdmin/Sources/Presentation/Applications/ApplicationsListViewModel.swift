import DedicationsDomain
import Foundation
import Observation

@MainActor
@Observable
final class ApplicationsListViewModel {
    enum State: Equatable {
        case loading
        case empty
        case content([Application])
        case failure(String)
    }

    private(set) var state: State
    private let repository: any ApplicationsRepository

    init(
        repository: any ApplicationsRepository,
        initialState: State = .loading
    ) {
        self.repository = repository
        state = initialState
    }

    func load() async {
        state = .loading
        do {
            let applications = try await repository.applications()
            state = applications.isEmpty ? .empty : .content(applications)
        } catch is CancellationError {
            return
        } catch {
            state = .failure(Self.message(for: error))
        }
    }

    private static func message(for error: Error) -> String {
        switch error as? RepositoryError {
        case .unauthorized:
            String(localized: "repository.error.unauthorized")
        case .forbidden:
            String(localized: "repository.error.forbidden")
        case .unavailable:
            String(localized: "repository.error.unavailable")
        case .invalidData:
            String(localized: "repository.error.invalidData")
        case let .operationFailed(reason):
            reason
        case .notFound, .conflict, nil:
            String(localized: "repository.error.generic")
        }
    }
}

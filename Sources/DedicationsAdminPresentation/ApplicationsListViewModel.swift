import DedicationsDomain
import Foundation
import Observation

/// Loads, filters, and updates application summaries for the administration list.
@MainActor
@Observable
public final class ApplicationsListViewModel {
    /// The list's complete loading and presentation state.
    public enum State: Equatable {
        case loading
        case empty
        case content([ApplicationSummary])
        case offline
        case failure(String)
    }

    /// The current loading or content state.
    public private(set) var state: State
    /// The local application search query.
    public var searchText = ""
    /// A non-blocking error produced by a row action.
    public private(set) var actionErrorMessage: String?
    /// Whether an application is being deleted.
    public private(set) var isDeleting = false

    /// Summaries matching the current search query.
    public var visibleSummaries: [ApplicationSummary] {
        guard case let .content(summaries) = state else {
            return []
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return summaries
        }
        return summaries.filter {
            $0.application.name.localizedStandardContains(query)
                || $0.application.bundleIdentifier.localizedStandardContains(query)
                || $0.id.value.localizedStandardContains(query)
        }
    }

    private let repository: any ApplicationsRepository
    private let records: (any DedicationRecordsRepository)?
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a list model with default user-facing error messages.
    public convenience init(
        repository: any ApplicationsRepository,
        records: (any DedicationRecordsRepository)? = nil,
        initialState: State = .loading
    ) {
        self.init(
            repository: repository,
            records: records,
            initialState: initialState,
            errorMessageProvider: Self.defaultMessage(for:)
        )
    }

    /// Creates a list model with an injectable error-message mapper.
    public init(
        repository: any ApplicationsRepository,
        records: (any DedicationRecordsRepository)?,
        initialState: State = .loading,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.repository = repository
        self.records = records
        state = initialState
        self.errorMessageProvider = errorMessageProvider
    }

    /// Loads application summaries using one repository query. A list that is already shown
    /// stays on screen, also when the reload fails.
    public func load() async {
        let isReload: Bool
        if case .content = state {
            isReload = true
        } else {
            isReload = false
            state = .loading
        }
        actionErrorMessage = nil
        do {
            let summaries = try await repository.applicationSummaries()
            state = summaries.isEmpty ? .empty : .content(summaries)
        } catch is CancellationError {
            return
        } catch {
            if isReload {
                actionErrorMessage = errorMessageProvider(error)
            } else if error as? RepositoryError == .unavailable {
                state = .offline
            } else {
                state = .failure(errorMessageProvider(error))
            }
        }
    }

    /// Deletes an application that has no dedications. Returns whether it was deleted.
    public func delete(id: ApplicationID) async -> Bool {
        guard !isDeleting, case let .content(summaries) = state else {
            return false
        }
        isDeleting = true
        actionErrorMessage = nil
        defer { isDeleting = false }

        do {
            try await repository.deleteApplication(id: id)
            let remaining = summaries.filter { $0.id != id }
            state = remaining.isEmpty ? .empty : .content(remaining)
            return true
        } catch is CancellationError {
            return false
        } catch RepositoryError.conflict {
            // Someone added a dedication since the list was loaded.
            actionErrorMessage = errorMessageProvider(ApplicationActionError.hasDedications)
            return false
        } catch {
            actionErrorMessage = errorMessageProvider(error)
            return false
        }
    }

    /// Forgets the error of the last action, for a screen that has not shown it yet.
    public func clearActionError() {
        actionErrorMessage = nil
    }

    /// Toggles an application's active state while preserving its counts.
    public func toggleActive(id: ApplicationID) async {
        guard case let .content(summaries) = state,
            let index = summaries.firstIndex(where: { $0.id == id })
        else {
            return
        }

        do {
            let summary = summaries[index]
            let application = summary.application
            let updated = try Application(
                id: application.id,
                name: application.name,
                bundleIdentifier: application.bundleIdentifier,
                supportedLanguages: application.supportedLanguages,
                defaultLanguage: application.defaultLanguage,
                isActive: !application.isActive,
                presentation: application.presentation,
                createdAt: application.createdAt,
                updatedAt: max(Date.now, application.updatedAt)
            )
            try await repository.save(updated)

            var updatedSummaries = summaries
            updatedSummaries[index] = try ApplicationSummary(
                application: updated,
                dedicationCount: summary.dedicationCount
            )
            state = .content(updatedSummaries)
            actionErrorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            actionErrorMessage = errorMessageProvider(error)
        }
    }

    /// Creates an editor model backed by the same repository.
    public func editorViewModel(application: Application?) -> ApplicationEditorViewModel {
        ApplicationEditorViewModel(
            application: application,
            isDefaultLanguageLocked: dedicationCount(of: application?.id) > 0,
            repository: repository,
            records: records,
            errorMessageProvider: errorMessageProvider
        )
    }

    private func dedicationCount(of id: ApplicationID?) -> Int {
        guard case let .content(summaries) = state else {
            return 0
        }
        return summaries.first { $0.id == id }?.dedicationCount ?? 0
    }

    private static func defaultMessage(for error: Error) -> String {
        if let actionError = error as? ApplicationActionError {
            switch actionError {
            case .hasDedications:
                return "This application has dedications, so it cannot be deleted."
            case .defaultLanguageLocked:
                return "The default language cannot change while the application has dedications."
            case let .languageInUse(language):
                return "Dedications, including removed ones, still have text in \(language)."
            }
        }

        switch error as? RepositoryError {
        case .unauthorized:
            return "Sign in to manage applications."
        case .forbidden:
            return "You do not have permission to manage applications."
        case .unavailable:
            return "The service is temporarily unavailable. Try again."
        case .invalidData:
            return "Stored application data is invalid."
        case let .operationFailed(reason):
            return reason
        case .notFound, .conflict, nil:
            return "The applications could not be loaded."
        }
    }
}

import DedicationsDomain
import Foundation
import Observation

/// Lists one application's dedications, and applies search, filters and list actions.
@MainActor
@Observable
public final class DedicationsViewModel {
    /// The list's loading and presentation state.
    public enum State: Equatable {
        case loading
        /// There is no application to hold dedications.
        case noApplications
        case content
        case offline
        case failure(String)
    }

    /// The current loading or content state.
    public private(set) var state = State.loading
    /// The applications to choose from.
    public private(set) var applications: [Application] = []
    /// The application whose dedications are listed.
    public private(set) var selectedApplicationID: ApplicationID?
    /// The dedication types, for filtering and labels.
    public private(set) var types: [DedicationType] = []
    /// Every record of the selected application, deleted ones included, in display order.
    public private(set) var records: [DedicationRecord] = []
    /// Text to look for in titles, names and descriptions, in every language.
    public var searchText = ""
    /// Lists only this type.
    public var typeFilter: DedicationTypeID?
    /// Lists only this publication status.
    public var statusFilter: PublicationStatus?
    /// Lists only featured, or only regular, dedications.
    public var prominenceFilter: DedicationProminence?
    /// A non-blocking error produced by an action or a reload.
    public private(set) var actionErrorMessage: String?
    /// Whether an action is running.
    public private(set) var isWorking = false

    /// The application whose dedications are listed.
    public var selectedApplication: Application? {
        applications.first { $0.id == selectedApplicationID }
    }

    /// The applications a dedication can be copied into.
    public var copyTargets: [Application] {
        applications.filter { $0.id != selectedApplicationID }
    }

    /// Records that are not deleted, after search and filters.
    public var visibleRecords: [DedicationRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return records.filter { record in
            record.deletedAt == nil
                && (typeFilter == nil || record.draft.typeId == typeFilter)
                && (statusFilter == nil || record.status == statusFilter)
                && (prominenceFilter == nil
                    || record.draft.isFeatured == (prominenceFilter == .featured))
                && (query.isEmpty || Self.matches(record, query))
        }
    }

    /// Soft-deleted records, which can be restored.
    public var deletedRecords: [DedicationRecord] {
        records.filter { $0.deletedAt != nil }
    }

    /// Whether search or a filter hides records. The list cannot be reordered then.
    public var isFiltering: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || typeFilter != nil || statusFilter != nil || prominenceFilter != nil
    }

    private let recordsRepository: any DedicationRecordsRepository
    private let applicationsRepository: any ApplicationsRepository
    private let typesRepository: any DedicationTypesRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a list model with default user-facing error messages.
    public convenience init(
        records: any DedicationRecordsRepository,
        applications: any ApplicationsRepository,
        types: any DedicationTypesRepository
    ) {
        self.init(
            records: records,
            applications: applications,
            types: types,
            errorMessageProvider: { _ in "The dedications could not be updated." }
        )
    }

    /// Creates a list model with an injectable error-message mapper.
    public init(
        records: any DedicationRecordsRepository,
        applications: any ApplicationsRepository,
        types: any DedicationTypesRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        recordsRepository = records
        applicationsRepository = applications
        typesRepository = types
        self.errorMessageProvider = errorMessageProvider
    }

    /// Loads the applications, the types and the selected application's records. A list that
    /// is already shown stays on screen when the reload fails.
    public func load() async {
        if state != .content {
            state = .loading
        }
        actionErrorMessage = nil
        do {
            applications = try await applicationsRepository.applications()
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            types = try await typesRepository.dedicationTypes()
            if selectedApplication == nil {
                selectedApplicationID = applications.first?.id
                records = []
            }
            guard let applicationID = selectedApplicationID else {
                state = .noApplications
                return
            }
            try await reloadRecords()
            // Choosing another application starts a load of its own.
            if applicationID == selectedApplicationID {
                state = .content
            }
        } catch is CancellationError {
            return
        } catch {
            report(error)
        }
    }

    /// Lists another application's dedications.
    public func select(applicationID: ApplicationID) async {
        guard applicationID != selectedApplicationID else {
            return
        }
        selectedApplicationID = applicationID
        records = []
        state = .loading
        await load()
    }

    /// Forgets the error of the last action, for a screen that has not shown it yet.
    public func clearActionError() {
        actionErrorMessage = nil
    }

    /// Creates an editor for one of an application's dedications, or for a new one.
    public func editorViewModel(
        for application: Application,
        record: DedicationRecord?
    ) -> DedicationEditorViewModel {
        DedicationEditorViewModel(
            record: record,
            application: application,
            records: recordsRepository,
            types: typesRepository,
            errorMessageProvider: errorMessageProvider
        )
    }

    /// Removes the search text and every filter.
    public func clearFilters() {
        searchText = ""
        typeFilter = nil
        statusFilter = nil
        prominenceFilter = nil
    }

    /// Moves the records at `offsets` of the unfiltered list so that they come before the
    /// record now at `destination`.
    public func move(fromOffsets offsets: IndexSet, toOffset destination: Int) async {
        let current = visibleRecords
        let moved = offsets.filter(current.indices.contains).map { current[$0].id }
        guard !isFiltering, !moved.isEmpty, let applicationID = selectedApplicationID else {
            return
        }
        // The nearest record before the destination that stays where it is.
        var anchor = current.indices
            .prefix(max(0, destination))
            .last { !offsets.contains($0) }
            .map { current[$0].id }
        await perform {
            // Shown at once, so that the row does not jump back while the move is saved.
            var reordered = current.filter { !moved.contains($0.id) }
            let target = reordered.firstIndex { $0.id == anchor }.map { $0 + 1 } ?? 0
            reordered.insert(contentsOf: current.filter { moved.contains($0.id) }, at: target)
            self.records = reordered + self.deletedRecords

            for id in moved {
                try await self.recordsRepository.move(
                    id, after: anchor, applicationId: applicationID)
                anchor = id
            }
        }
    }

    /// Adds a draft copy at the end of the same application's list.
    public func duplicate(_ record: DedicationRecord) async {
        await perform {
            _ = try await self.recordsRepository.copy(
                record.id,
                from: record.applicationId,
                to: record.applicationId,
                newId: try Self.newID()
            )
        }
    }

    /// Creates a draft in another application. Returns whether it was created.
    public func copy(_ record: DedicationRecord, to target: ApplicationID) async -> Bool {
        await perform {
            _ = try await self.recordsRepository.copy(
                record.id,
                from: record.applicationId,
                to: target,
                newId: try Self.newID()
            )
        }
    }

    /// Moves a dedication to the trash and withdraws its public version.
    public func delete(_ record: DedicationRecord) async {
        await perform {
            _ = try await self.recordsRepository.delete(record.reference)
        }
    }

    /// Brings a dedication back from the trash. It is not public until published again.
    public func restore(_ record: DedicationRecord) async {
        await perform {
            _ = try await self.recordsRepository.restore(record.reference)
        }
    }

    /// Removes a dedication in the trash for good.
    public func deletePermanently(_ record: DedicationRecord) async {
        await perform {
            try await self.recordsRepository.deletePermanently(record.reference)
        }
    }

    /// Runs an action and reloads the list. Returns whether the action itself succeeded, so that
    /// a failed reload does not invite the administrator to repeat it.
    @discardableResult
    private func perform(_ action: () async throws -> Void) async -> Bool {
        guard !isWorking else {
            return false
        }
        isWorking = true
        actionErrorMessage = nil
        defer { isWorking = false }

        var failure: (any Error)?
        do {
            try await action()
        } catch is CancellationError {
            return false
        } catch {
            failure = error
        }
        let succeeded = failure == nil
        // Also after a failure, which can follow changes that did succeed.
        do {
            try await reloadRecords()
        } catch is CancellationError {
            return succeeded
        } catch {
            failure = failure ?? error
        }
        if let failure {
            actionErrorMessage = errorMessageProvider(failure)
        }
        return succeeded
    }

    private func reloadRecords() async throws {
        guard let applicationID = selectedApplicationID else {
            return
        }
        let loaded = try await recordsRepository.records(applicationId: applicationID)
        // Another application may have been selected meanwhile.
        guard applicationID == selectedApplicationID else {
            return
        }
        records = loaded
    }

    private func report(_ error: any Error) {
        if state == .content {
            actionErrorMessage = errorMessageProvider(error)
        } else if error as? RepositoryError == .unavailable {
            state = .offline
        } else {
            state = .failure(errorMessageProvider(error))
        }
    }

    private static func matches(_ record: DedicationRecord, _ query: String) -> Bool {
        record.draft.translations.values.contains { translation in
            translation.title.localizedStandardContains(query)
                || translation.name.localizedStandardContains(query)
                || translation.description?.localizedStandardContains(query) == true
        }
    }

    private static func newID() throws -> DedicationID {
        try DedicationID("dedication-\(UUID().uuidString.lowercased())")
    }
}

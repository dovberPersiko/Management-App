import DedicationsDomain
import Foundation
import Observation

/// Lists dedication types and applies the actions on them.
@MainActor
@Observable
public final class DedicationTypesViewModel {
    /// The list's loading and presentation state.
    public enum State: Equatable {
        case loading
        case empty
        case content([DedicationType])
        case offline
        case failure(String)
    }

    /// The current loading or content state.
    public private(set) var state = State.loading
    /// How many dedications use each listed type.
    public private(set) var referenceCounts: [DedicationTypeID: Int] = [:]
    /// A non-blocking error produced by an action.
    public private(set) var actionErrorMessage: String?
    /// Whether an action is running.
    public private(set) var isWorking = false

    /// Default types that are not in the list.
    public var missingDefaults: [DedicationType] {
        Self.missingDefaults(in: types)
    }

    private var types: [DedicationType] {
        if case let .content(types) = state {
            types
        } else {
            []
        }
    }

    private let repository: any DedicationTypesRepository
    private let errorMessageProvider: @MainActor (Error) -> String

    /// Creates a list model with default user-facing error messages.
    public convenience init(repository: any DedicationTypesRepository) {
        self.init(repository: repository, errorMessageProvider: Self.defaultMessage(for:))
    }

    /// Creates a list model with an injectable error-message mapper.
    public init(
        repository: any DedicationTypesRepository,
        errorMessageProvider: @escaping @MainActor (Error) -> String
    ) {
        self.repository = repository
        self.errorMessageProvider = errorMessageProvider
    }

    /// Loads the types. A list that is already shown stays on screen when the reload fails.
    public func load() async {
        if types.isEmpty {
            state = .loading
        }
        actionErrorMessage = nil
        await reload()
    }

    /// Adds the default types that are missing, after the existing ones.
    public func addDefaultTypes() async {
        await perform {
            // Read again, so that a default added and renamed elsewhere is not replaced.
            let current = try await self.repository.dedicationTypes()
            var positions = current.map(\.sortOrder)
            for type in Self.missingDefaults(in: current) {
                let position = DisplayOrder.positionAtEnd(of: positions)
                try await self.repository.save(type.moved(to: position))
                positions.append(position)
            }
        }
    }

    /// Archives an active type, or restores an archived one.
    public func toggleArchived(id: DedicationTypeID) async {
        await perform {
            // Read again, so that a change made elsewhere is kept.
            let type = try await self.repository.dedicationType(id: id)
            try await self.repository.save(
                DedicationType(
                    id: type.id,
                    localizedTitles: type.localizedTitles,
                    sortOrder: type.sortOrder,
                    isActive: !type.isActive
                )
            )
        }
    }

    /// Deletes a type that no dedication uses.
    public func delete(id: DedicationTypeID) async {
        await perform {
            do {
                try await self.repository.deleteDedicationType(id: id)
            } catch RepositoryError.conflict {
                throw DedicationTypeActionError.inUse
            }
        }
    }

    /// Moves the types at `offsets` so that they come before the item now at `destination`, as a
    /// list's reorder control reports it.
    public func move(fromOffsets offsets: IndexSet, toOffset destination: Int) async {
        let current = types
        let moved = offsets.filter(current.indices.contains).map { current[$0].id }
        guard !moved.isEmpty else {
            return
        }
        // The nearest item before the destination that stays where it is.
        var anchor = current.indices
            .prefix(max(0, destination))
            .last { !offsets.contains($0) }
            .map { current[$0].id }
        await perform {
            // Shown at once, so that the row does not jump back while the move is saved.
            var reordered = current.filter { !moved.contains($0.id) }
            let target = reordered.firstIndex { $0.id == anchor }.map { $0 + 1 } ?? 0
            reordered.insert(
                contentsOf: current.filter { moved.contains($0.id) }, at: target)
            self.state = .content(reordered)

            for id in moved {
                try await self.repository.moveDedicationType(id: id, after: anchor)
                anchor = id
            }
        }
    }

    /// Creates an editor for a type, or for a new one when `type` is `nil`.
    public func editorViewModel(type: DedicationType?) -> DedicationTypeEditorViewModel {
        DedicationTypeEditorViewModel(
            type: type,
            repository: repository,
            errorMessageProvider: errorMessageProvider
        )
    }

    private func perform(_ action: () async throws -> Void) async {
        guard !isWorking else {
            return
        }
        isWorking = true
        actionErrorMessage = nil
        defer { isWorking = false }

        var failure: (any Error)?
        do {
            try await action()
        } catch is CancellationError {
            return
        } catch {
            failure = error
        }
        // Also after a failure, which can follow changes that did succeed.
        await reload()
        guard let failure else {
            return
        }
        // Only the list has room for an error beside its content.
        if state == .empty {
            state = .failure(errorMessageProvider(failure))
        } else {
            actionErrorMessage = errorMessageProvider(failure)
        }
    }

    private func reload() async {
        do {
            let loaded = try await repository.dedicationTypes()
            referenceCounts = try await repository.referenceCounts()
            state = loaded.isEmpty ? .empty : .content(loaded)
        } catch is CancellationError {
            return
        } catch {
            if !types.isEmpty {
                actionErrorMessage = errorMessageProvider(error)
            } else if error as? RepositoryError == .unavailable {
                state = .offline
            } else {
                state = .failure(errorMessageProvider(error))
            }
        }
    }

    private static func missingDefaults(in types: [DedicationType]) -> [DedicationType] {
        let existing = Set(types.map(\.id))
        let defaults = (try? DedicationType.defaults()) ?? []
        return defaults.filter { !existing.contains($0.id) }
    }

    private static func defaultMessage(for error: Error) -> String {
        switch error as? DedicationTypeActionError {
        case .titleRequired:
            return "Enter a title in at least one language."
        case .invalidLanguage:
            return "Enter a valid language tag, such as en or he."
        case .duplicateLanguage:
            return "That language already has a title."
        case .tooManyLanguages:
            return "A type can have titles in at most five languages."
        case .inUse:
            return "Dedications use this type. Archive it instead."
        case nil:
            return "The dedication types could not be updated."
        }
    }
}

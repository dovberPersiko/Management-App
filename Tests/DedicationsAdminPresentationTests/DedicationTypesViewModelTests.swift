import DedicationsAdminPresentation
import DedicationsDomain
import DedicationsTestSupport
import Foundation
import Testing

@MainActor
struct DedicationTypesViewModelTests {
    @Test
    func defaultTypesAreAddedInOrderAfterExistingOnes() async throws {
        let existing = try type("memorial", position: 0)
        let repository = try ScriptedDedicationTypesRepository([existing])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        await viewModel.addDefaultTypes()

        let stored = try await repository.dedicationTypes()
        #expect(
            stored.map(\.id.value) == ["memorial", "recovery", "success", "blessing", "merit"])
        #expect(stored.first == existing)
        #expect(viewModel.missingDefaults.isEmpty)
    }

    @Test
    func emptyAndOfflineStatesAreDistinct() async throws {
        let repository = try ScriptedDedicationTypesRepository()
        let viewModel = DedicationTypesViewModel(repository: repository)

        await viewModel.load()
        #expect(viewModel.state == .empty)
        #expect(viewModel.missingDefaults.count == 5)

        await repository.failReads(with: .unavailable)
        await viewModel.load()
        #expect(viewModel.state == .offline)
    }

    @Test
    func aFailedReloadKeepsTheShownList() async throws {
        let first = try type("first", position: 0)
        let repository = try ScriptedDedicationTypesRepository([first])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        await repository.failReads(with: .unavailable)
        await viewModel.load()

        #expect(viewModel.state == .content([first]))
        #expect(viewModel.actionErrorMessage != nil)
    }

    @Test(
        arguments: [
            (from: [2], to: 0, expected: ["c", "a", "b"]),
            (from: [0], to: 3, expected: ["b", "c", "a"]),
            (from: [0, 1], to: 3, expected: ["c", "a", "b"]),
            (from: [1], to: 1, expected: ["a", "b", "c"]),
        ]
    )
    func movingFollowsTheListDestination(from: [Int], to: Int, expected: [String]) async throws {
        let repository = try ScriptedDedicationTypesRepository([
            try type("a", position: 0),
            try type("b", position: 1),
            try type("c", position: 2),
        ])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        await viewModel.move(fromOffsets: IndexSet(from), toOffset: to)

        let stored = try await repository.dedicationTypes()
        #expect(stored.map(\.id.value) == expected)
        #expect(viewModel.actionErrorMessage == nil)
    }

    @Test
    func archivingKeepsTheTitleAndPosition() async throws {
        let first = try type("first", position: 7)
        let repository = try ScriptedDedicationTypesRepository([first])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        await viewModel.toggleArchived(id: first.id)
        let archived = try await repository.dedicationType(id: first.id)
        #expect(!archived.isActive)
        #expect(archived.localizedTitles == first.localizedTitles)
        #expect(archived.sortOrder == 7)

        await viewModel.toggleArchived(id: first.id)
        #expect(try await repository.dedicationType(id: first.id) == first)
    }

    @Test
    func deletingATypeInUseSuggestsArchiving() async throws {
        let first = try type("first", position: 0)
        let repository = try ScriptedDedicationTypesRepository([first])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()
        await repository.refuseDeletion()

        await viewModel.delete(id: first.id)

        #expect(viewModel.state == .content([first]))
        #expect(
            viewModel.actionErrorMessage == "Dedications use this type. Archive it instead.")
    }

    @Test
    func renamingDoesNotRestoreATypeArchivedElsewhere() async throws {
        let first = try type("first", position: 0)
        let repository = try ScriptedDedicationTypesRepository([first])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()
        let editor = viewModel.editorViewModel(type: first)

        await viewModel.toggleArchived(id: first.id)
        editor.titles[1].text = "Renamed"
        #expect(await editor.save())

        let stored = try await repository.dedicationType(id: first.id)
        #expect(!stored.isActive)
        #expect(stored.localizedTitles.count == 2)
    }

    @Test
    func addingDefaultsKeepsOneThatWasRenamedElsewhere() async throws {
        let repository = try ScriptedDedicationTypesRepository()
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()
        let renamed = try type("merit", position: 0)
        try await repository.save(renamed)

        await viewModel.addDefaultTypes()

        #expect(try await repository.dedicationType(id: renamed.id) == renamed)
        #expect(try await repository.dedicationTypes().count == 5)
    }

    @Test
    func aFailedActionOnAnEmptyListIsShown() async throws {
        let viewModel = DedicationTypesViewModel(
            repository: try ScriptedDedicationTypesRepository())
        await viewModel.load()

        await viewModel.toggleArchived(id: try DedicationTypeID("missing"))

        #expect(viewModel.state == .failure("The dedication types could not be updated."))
    }

    @Test
    func titlesFollowTheInterfaceLanguage() throws {
        let merit = try #require(try DedicationType.defaults().last)
        #expect(merit.title(for: Locale(identifier: "en_US")) == "In merit of")
        #expect(merit.title(for: Locale(identifier: "he_IL")) == "לזכות")
        #expect(merit.title(for: Locale(identifier: "fr_FR")) == "לזכות")
    }

    @Test
    func referenceCountsAreShownAndAUsedTypeStays() async throws {
        let first = try type("first", position: 0)
        let repository = try InMemoryDedicationTypesRepository(
            dedicationTypes: [first],
            references: [first.id: 3]
        )
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        #expect(viewModel.referenceCounts == [first.id: 3])

        await viewModel.delete(id: first.id)
        #expect(viewModel.state == .content([first]))
        #expect(
            viewModel.actionErrorMessage == "Dedications use this type. Archive it instead.")
    }

    @Test
    func anUnusedTypeIsDeleted() async throws {
        let first = try type("first", position: 0)
        let repository = try ScriptedDedicationTypesRepository([first])
        let viewModel = DedicationTypesViewModel(repository: repository)
        await viewModel.load()

        await viewModel.delete(id: first.id)

        #expect(viewModel.state == .empty)
    }

    @Test
    func aNewTypeIsSavedAtTheEnd() async throws {
        let repository = try ScriptedDedicationTypesRepository([try type("first", position: 5)])
        let editor = DedicationTypesViewModel(repository: repository)
            .editorViewModel(type: nil)

        #expect(await !editor.save())
        #expect(editor.errorMessage == "Enter a title in at least one language.")

        editor.titles[1].text = "  In honor of "
        #expect(await editor.save())

        let added = try #require(try await repository.dedicationTypes().last)
        #expect(added.id.value.hasPrefix("type-"))
        #expect(added.sortOrder > 5)
        #expect(added.isActive)
        #expect(added.localizedTitles == [try LanguageIdentifier("en"): "In honor of"])
    }

    @Test
    func editingKeepsAPositionChangedElsewhere() async throws {
        let first = try type("first", position: 0)
        let second = try type("second", position: 1_000)
        let repository = try ScriptedDedicationTypesRepository([first, second])
        let editor = DedicationTypesViewModel(repository: repository)
            .editorViewModel(type: first)

        try await repository.moveDedicationType(id: first.id, after: second.id)
        editor.titles[1].text = "Renamed"
        #expect(await editor.save())

        let stored = try await repository.dedicationTypes()
        #expect(stored.map(\.id) == [second.id, first.id])
    }

    @Test
    func languageFieldsAreValidatedAndLimited() async throws {
        let repository = try ScriptedDedicationTypesRepository()
        let editor = DedicationTypesViewModel(repository: repository)
            .editorViewModel(type: nil)

        editor.languageInput = "!"
        editor.addLanguage()
        #expect(editor.errorMessage != nil)
        editor.languageInput = "en"
        editor.addLanguage()
        #expect(editor.errorMessage == "That language already has a title.")

        for language in ["fr", "es", "de", "ru"] {
            editor.languageInput = language
            editor.addLanguage()
        }
        for index in editor.titles.indices {
            editor.titles[index].text = "Title"
        }
        #expect(await !editor.save())
        #expect(editor.errorMessage == "A type can have titles in at most five languages.")
    }

    private func type(_ id: String, position: Int) throws -> DedicationType {
        try DedicationType(
            id: DedicationTypeID(id),
            localizedTitles: [LanguageIdentifier("he"): id],
            sortOrder: position,
            isActive: true
        )
    }
}

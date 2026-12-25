import DedicationsDomain
import Testing

/// The behavior every `DedicationRecordsRepository` must have.
///
/// Run all cases against an implementation. The factory receives the applications to create and
/// returns a repository that knows them. A backend that checks dedication types must also have
/// the type `typeId`.
public enum DedicationRecordsContract: String, CaseIterable, Sendable {
    case createsDraftsAtTheEnd
    case refusesReusedIdentifier
    case reportsMissingRecord
    case publishesOnlyOnRequest
    case requiresDefaultLanguageToPublish
    case refusesStaleWrite
    case keepsPublishedVersionWhenWithdrawn
    case archivesAndUnarchives
    case restoresDeletedRecordWithoutPublishing
    case permanentlyDeletesOnlyDeletedRecords
    case movesWithoutInvalidatingReferences
    case copiesOnlySupportedLanguages
    case dropsUnsupportedLanguages
    case scopesRecordsToTheirApplication
    case emitsChanges

    /// The dedication type that every record in these scenarios uses.
    public static var typeId: String { ContractFixtures.typeId }

    /// Creates the repository under test.
    public typealias MakeRepository =
        @Sendable (_ applications: [Application]) async throws -> any DedicationRecordsRepository

    /// Runs this scenario and records an issue for every broken expectation.
    public func verify(_ makeRepository: MakeRepository) async throws {
        let application = try ContractFixtures.application(languages: ["he", "en"])
        let other = try ContractFixtures.application(languages: ["he"])
        let repository = try await makeRepository([application, other])
        let app = application.id
        let first = try DedicationID(ContractFixtures.uniqueIdentifier("first"))
        let second = try DedicationID(ContractFixtures.uniqueIdentifier("second"))
        let third = try DedicationID(ContractFixtures.uniqueIdentifier("third"))

        switch self {
        case .createsDraftsAtTheEnd:
            let one = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            let two = try await repository.create(
                ContractFixtures.content(), id: second, applicationId: app)
            #expect(one.status == .draft)
            #expect(one.publicContent == nil)
            #expect(one.sortOrder < two.sortOrder)
            #expect(try await repository.records(applicationId: app).map(\.id) == [first, second])
            #expect(try await repository.record(id: first, applicationId: app).draft == one.draft)

        case .refusesReusedIdentifier:
            _ = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            await expectConflict {
                try await repository.create(
                    ContractFixtures.content(), id: first, applicationId: app)
            }

        case .reportsMissingRecord:
            await expectNotFound(.dedication) {
                try await repository.record(id: first, applicationId: app)
            }

        case .publishesOnlyOnRequest:
            let draft = try await repository.create(
                ContractFixtures.content(name: "First"), id: first, applicationId: app)
            let published = try await repository.publish(draft.reference)
            #expect(published.publicContent == draft.draft)

            let edited = try await repository.updateDraft(
                ContractFixtures.content(name: "Second"), of: published.reference)
            #expect(edited.publicContent == draft.draft)
            #expect(edited.hasUnpublishedChanges)

            let republished = try await repository.publish(edited.reference)
            #expect(republished.publicContent == edited.draft)

        case .requiresDefaultLanguageToPublish:
            let draft = try await repository.create(
                ContractFixtures.content(["en"]), id: first, applicationId: app)
            await #expect(throws: DomainValidationError.self) {
                try await repository.publish(draft.reference)
            }
            #expect(try await repository.record(id: first, applicationId: app).status == .draft)

        case .refusesStaleWrite:
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            let newer = try await repository.updateDraft(
                ContractFixtures.content(name: "Newer"), of: draft.reference)
            await expectConflict {
                try await repository.updateDraft(
                    ContractFixtures.content(name: "Older"), of: draft.reference)
            }
            await expectConflict { try await repository.publish(draft.reference) }
            let stored = try await repository.record(id: first, applicationId: app)
            #expect(stored.draft == newer.draft)
            #expect(stored.status == .draft)

        case .keepsPublishedVersionWhenWithdrawn:
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            await #expect(throws: DomainValidationError.self) {
                try await repository.unpublish(draft.reference)
            }
            let published = try await repository.publish(draft.reference)
            let withdrawn = try await repository.unpublish(published.reference)
            #expect(withdrawn.status == .unpublished)
            #expect(withdrawn.publicContent == nil)
            #expect(withdrawn.published == draft.draft)

        case .archivesAndUnarchives:
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            let published = try await repository.publish(draft.reference)
            let archived = try await repository.archive(published.reference)
            #expect(archived.status == .archived)
            #expect(archived.publicContent == nil)
            let restored = try await repository.unarchive(archived.reference)
            #expect(restored.status == .draft)
            #expect(restored.publicContent == nil)

        case .restoresDeletedRecordWithoutPublishing:
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            let published = try await repository.publish(draft.reference)
            let deleted = try await repository.delete(published.reference)
            #expect(deleted.deletedAt != nil)
            #expect(deleted.publicContent == nil)
            await #expect(throws: DomainValidationError.self) {
                try await repository.publish(deleted.reference)
            }
            let restored = try await repository.restore(deleted.reference)
            #expect(restored.deletedAt == nil)
            #expect(restored.status == .unpublished)

        case .permanentlyDeletesOnlyDeletedRecords:
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            await #expect(throws: DomainValidationError.self) {
                try await repository.deletePermanently(draft.reference)
            }
            let deleted = try await repository.delete(draft.reference)
            try await repository.deletePermanently(deleted.reference)
            #expect(try await repository.records(applicationId: app).isEmpty)

        case .movesWithoutInvalidatingReferences:
            var created: [DedicationRecord] = []
            for id in [first, second, third] {
                created.append(
                    try await repository.create(
                        ContractFixtures.content(), id: id, applicationId: app))
            }
            try await repository.move(third, after: nil, applicationId: app)
            #expect(
                try await repository.records(applicationId: app).map(\.id)
                    == [third, first, second])
            try await repository.move(third, after: first, applicationId: app)
            #expect(
                try await repository.records(applicationId: app).map(\.id)
                    == [first, third, second])
            _ = try await repository.publish(created[2].reference)
            await expectNotFound(.dedication) {
                try await repository.move(
                    first, after: DedicationID("missing"), applicationId: app)
            }
            let current = try await repository.record(id: second, applicationId: app)
            _ = try await repository.delete(current.reference)
            await expectNotFound(.dedication) {
                try await repository.move(second, after: nil, applicationId: app)
            }
            await expectNotFound(.dedication) {
                try await repository.move(first, after: second, applicationId: app)
            }

        case .copiesOnlySupportedLanguages:
            let source = try await repository.create(
                ContractFixtures.content(["he", "en"]), id: first, applicationId: app)
            _ = try await repository.publish(source.reference)
            let copy = try await repository.copy(first, from: app, to: other.id, newId: second)
            #expect(copy.applicationId == other.id)
            #expect(copy.status == .draft)
            #expect(copy.published == nil)
            #expect(copy.draft.translations == (try ContractFixtures.translations(["he"])))

            _ = try await repository.create(
                ContractFixtures.content(["en"]), id: third, applicationId: app)
            await #expect(throws: DomainValidationError.translationsEmpty) {
                try await repository.copy(third, from: app, to: other.id, newId: third)
            }
            await expectConflict {
                try await repository.copy(first, from: app, to: other.id, newId: second)
            }
            let current = try await repository.record(id: first, applicationId: app)
            _ = try await repository.delete(current.reference)
            await #expect(throws: DomainValidationError.dedicationDeleted) {
                try await repository.copy(first, from: app, to: other.id, newId: third)
            }

        case .dropsUnsupportedLanguages:
            let created = try await repository.create(
                ContractFixtures.content(["he", "en"]), id: first, applicationId: other.id)
            #expect(created.draft.translations == (try ContractFixtures.translations(["he"])))
            let edited = try await repository.updateDraft(
                ContractFixtures.content(["he", "en"], name: "Edited"), of: created.reference)
            #expect(Set(edited.draft.translations.keys) == [try LanguageIdentifier("he")])
            await #expect(throws: DomainValidationError.translationsEmpty) {
                try await repository.updateDraft(
                    ContractFixtures.content(["en"]), of: edited.reference)
            }

        case .scopesRecordsToTheirApplication:
            _ = try await repository.create(
                ContractFixtures.content(name: "One"), id: first, applicationId: app)
            let twin = try await repository.create(
                ContractFixtures.content(name: "Two"), id: first, applicationId: other.id)
            let original = try await repository.record(id: first, applicationId: app)
            _ = try await repository.delete(original.reference)
            #expect(
                try await repository.record(id: first, applicationId: other.id).revision
                    == twin.revision)
            #expect(try await repository.records(applicationId: other.id).map(\.id) == [first])

        case .emitsChanges:
            var changes = await repository.recordChanges(applicationId: app).makeAsyncIterator()
            _ = try await ContractFixtures.snapshot(from: &changes) { $0.isEmpty }
            let draft = try await repository.create(
                ContractFixtures.content(), id: first, applicationId: app)
            _ = try await ContractFixtures.snapshot(from: &changes) { $0.map(\.id) == [first] }
            _ = try await repository.publish(draft.reference)
            _ = try await ContractFixtures.snapshot(from: &changes) {
                $0.first?.status == .published
            }
        }
    }

    private func expectConflict<Result>(_ operation: () async throws -> Result) async {
        let error = await #expect(throws: RepositoryError.self) { _ = try await operation() }
        guard case .conflict(.dedication, _) = error else {
            Issue.record("Expected a dedication conflict, got \(String(describing: error)).")
            return
        }
    }

    private func expectNotFound<Result>(
        _ resource: RepositoryResource,
        _ operation: () async throws -> Result
    ) async {
        let error = await #expect(throws: RepositoryError.self) { _ = try await operation() }
        guard case .notFound(resource, _) = error else {
            Issue.record("Expected a missing record, got \(String(describing: error)).")
            return
        }
    }
}

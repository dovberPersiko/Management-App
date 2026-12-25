import DedicationsDomain
import Foundation

#if DEBUG
    /// Sample dedications kept in memory, for previews and UI tests.
    actor PreviewDedicationRecordsRepository: DedicationRecordsRepository {
        private var values = PreviewFixtures.records

        func records(applicationId: ApplicationID) async throws -> [DedicationRecord] {
            values
                .filter { $0.applicationId == applicationId }
                .sorted { $0.sortOrder < $1.sortOrder }
        }

        func record(
            id: DedicationID,
            applicationId: ApplicationID
        ) async throws -> DedicationRecord {
            try values[offset(of: id, in: applicationId)]
        }

        func create(
            _ content: DedicationContent,
            id: DedicationID,
            applicationId: ApplicationID
        ) async throws -> DedicationRecord {
            let positions = values.filter { $0.applicationId == applicationId }.map(\.sortOrder)
            let record = try DedicationRecord(
                newDraft: content,
                id: id,
                applicationId: applicationId,
                sortOrder: DisplayOrder.positionAtEnd(of: positions),
                createdAt: .now
            )
            values.append(record)
            return record
        }

        func updateDraft(
            _ content: DedicationContent,
            of reference: DedicationRecordReference
        ) async throws -> DedicationRecord {
            try change(reference) { try $0.editingDraft(content, at: .now) }
        }

        func publish(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            guard
                let application = PreviewFixtures.applications
                    .first(where: { $0.id == reference.applicationId })
            else {
                throw RepositoryError.notFound(
                    resource: .application, id: reference.applicationId.value)
            }
            return try change(reference) { try $0.publishing(in: application, at: .now) }
        }

        func unpublish(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            try change(reference) { try $0.unpublishing(at: .now) }
        }

        func archive(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            try change(reference) { try $0.archiving(at: .now) }
        }

        func unarchive(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            try change(reference) { try $0.unarchiving(at: .now) }
        }

        func delete(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            try change(reference) { try $0.deleting(at: .now) }
        }

        func restore(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
            try change(reference) { try $0.restoringDeleted(at: .now) }
        }

        func deletePermanently(_ reference: DedicationRecordReference) async throws {
            values.remove(at: try offset(of: reference.id, in: reference.applicationId))
        }

        func move(
            _ id: DedicationID,
            after anchor: DedicationID?,
            applicationId: ApplicationID
        ) async throws {
            let ordered = try await records(applicationId: applicationId)
                .filter { $0.deletedAt == nil }
            let changes = DisplayOrder.positions(
                moving: id,
                after: anchor,
                in: ordered.map { (id: $0.id, position: $0.sortOrder) }
            )
            for (changed, position) in changes {
                let found = try offset(of: changed, in: applicationId)
                values[found] = try values[found].reordering(to: position, at: .now)
            }
        }

        func copy(
            _ id: DedicationID,
            from sourceId: ApplicationID,
            to targetId: ApplicationID,
            newId: DedicationID
        ) async throws -> DedicationRecord {
            let source = try values[offset(of: id, in: sourceId)]
            let languages =
                PreviewFixtures.applications.first { $0.id == targetId }?.supportedLanguages ?? []
            return try await create(
                source.draft.restricted(to: languages),
                id: newId,
                applicationId: targetId
            )
        }

        func recordChanges(
            applicationId: ApplicationID
        ) async -> AsyncThrowingStream<[DedicationRecord], any Error> {
            let current = (try? await records(applicationId: applicationId)) ?? []
            return AsyncThrowingStream { continuation in
                continuation.yield(current)
                continuation.finish()
            }
        }

        private func offset(of id: DedicationID, in applicationId: ApplicationID) throws -> Int {
            guard
                let index = values.firstIndex(where: {
                    $0.id == id && $0.applicationId == applicationId
                })
            else {
                throw RepositoryError.notFound(resource: .dedication, id: id.value)
            }
            return index
        }

        private func change(
            _ reference: DedicationRecordReference,
            _ apply: (DedicationRecord) throws -> DedicationRecord
        ) throws -> DedicationRecord {
            let found = try offset(of: reference.id, in: reference.applicationId)
            values[found] = try apply(values[found])
            return values[found]
        }
    }
#endif

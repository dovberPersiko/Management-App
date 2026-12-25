import DedicationsDomain

#if DEBUG
    actor PreviewDedicationTypesRepository: DedicationTypesRepository {
        private var values = PreviewFixtures.dedicationTypes

        func dedicationTypes() async throws -> [DedicationType] {
            values
        }

        /// Only the sample "memorial" type is in use.
        func referenceCounts() async throws -> [DedicationTypeID: Int] {
            values.reduce(into: [:]) { counts, type in
                counts[type.id] = type.id.value == "memorial" ? 12 : 0
            }
        }

        func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
            guard let value = values.first(where: { $0.id == id }) else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }
            return value
        }

        func save(_ dedicationType: DedicationType) async throws {
            if let index = values.firstIndex(where: { $0.id == dedicationType.id }) {
                values[index] = try dedicationType.moved(to: values[index].sortOrder)
            } else {
                values.append(dedicationType)
            }
        }

        func deleteDedicationType(id: DedicationTypeID) async throws {
            values.removeAll { $0.id == id }
        }

        func moveDedicationType(
            id: DedicationTypeID,
            after anchor: DedicationTypeID?
        ) async throws {
            guard let index = values.firstIndex(where: { $0.id == id }) else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }
            let moved = values.remove(at: index)
            let target = values.firstIndex { $0.id == anchor }.map { $0 + 1 } ?? 0
            values.insert(moved, at: target)
        }
    }
#endif

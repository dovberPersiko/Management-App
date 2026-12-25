import DedicationsDomain

#if DEBUG
    actor PreviewDedicationTypesRepository: DedicationTypesRepository {
        private var values = PreviewFixtures.dedicationTypes

        func dedicationTypes() async throws -> [DedicationType] {
            values
        }

        func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
            guard let value = values.first(where: { $0.id == id }) else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }
            return value
        }

        func save(_ dedicationType: DedicationType) async throws {
            values.removeAll { $0.id == dedicationType.id }
            values.append(dedicationType)
        }

        func deleteDedicationType(id: DedicationTypeID) async throws {
            values.removeAll { $0.id == id }
        }
    }
#endif

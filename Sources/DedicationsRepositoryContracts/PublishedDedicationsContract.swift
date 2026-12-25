import DedicationsDomain
import Foundation
import Testing

/// The behavior every `PublishedDedicationsRepository` must have.
///
/// The factory makes the given dedications public and returns a repository that reads them.
public enum PublishedDedicationsContract: String, CaseIterable, Sendable {
    case returnsOneApplicationInDisplayOrder

    /// Creates the repository under test.
    public typealias MakeRepository =
        @Sendable (_ published: [PublishedDedication]) async throws
        -> any PublishedDedicationsRepository

    /// Runs this scenario and records an issue for every broken expectation.
    public func verify(_ makeRepository: MakeRepository) async throws {
        let application = try ContractFixtures.application(languages: ["he"])
        let other = try ContractFixtures.application(languages: ["he"])
        let later = try dedication(in: application.id, sortOrder: 2)
        let sooner = try dedication(in: application.id, sortOrder: 1)
        let foreign = try dedication(in: other.id, sortOrder: 0)
        let repository = try await makeRepository([later, sooner, foreign])

        switch self {
        case .returnsOneApplicationInDisplayOrder:
            let published = try await repository.publishedDedications(
                applicationId: application.id)
            #expect(published.map(\.id) == [sooner.id, later.id])
        }
    }

    private func dedication(
        in applicationId: ApplicationID,
        sortOrder: Int
    ) throws -> PublishedDedication {
        try PublishedDedication(
            id: DedicationID(ContractFixtures.uniqueIdentifier("public")),
            applicationId: applicationId,
            typeId: DedicationTypeID(ContractFixtures.typeId),
            typeTitles: [LanguageIdentifier("he"): "לעילוי נשמת"],
            translations: ContractFixtures.translations(["he"]),
            isFeatured: false,
            placements: [.splash],
            startDate: nil,
            endDate: nil,
            sortOrder: sortOrder,
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }
}

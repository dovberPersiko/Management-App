import DedicationsAdminPresentation
import DedicationsDomain
import Foundation
import Testing

struct DedicationTimingTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test
    func describesWhatIsPublic() throws {
        let end = start.addingTimeInterval(60)
        let record = try record(start: start, end: end, published: true)

        #expect(
            DedicationTiming(of: record, at: start.addingTimeInterval(-1)) == .startsAt(start))
        #expect(DedicationTiming(of: record, at: start) == .endsAt(end))
        #expect(DedicationTiming(of: record, at: end) == .ended(end))
    }

    @Test
    func saysNothingForDraftsOrPermanentOnes() throws {
        #expect(
            DedicationTiming(
                of: try record(start: start, end: nil, published: false), at: start) == nil)
        #expect(
            DedicationTiming(
                of: try record(start: nil, end: nil, published: true), at: start) == nil)
    }

    private func record(start: Date?, end: Date?, published: Bool) throws -> DedicationRecord {
        let content = try DedicationContent(
            typeId: DedicationTypeID("memorial"),
            translations: [
                LanguageIdentifier("he"): DedicationTranslation(title: "כותרת", name: "שם")
            ],
            isFeatured: false,
            placements: [.dedicationsScreen],
            schedule: PublicationSchedule(startDate: start, endDate: end)
        )
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        return try DedicationRecord(
            id: DedicationID("record"),
            applicationId: ApplicationID("app"),
            status: published ? .published : .draft,
            draft: content,
            published: published ? content : nil,
            sortOrder: 0,
            deletedAt: nil,
            createdAt: date,
            updatedAt: date,
            revision: 0
        )
    }
}

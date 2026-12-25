import DedicationsDomain
import Foundation

/// When a published dedication is seen, relative to a moment.
public enum DedicationTiming: Equatable, Sendable {
    /// Readers see it from this instant.
    case startsAt(Date)
    /// Readers see it until this instant.
    case endsAt(Date)
    /// Readers stopped seeing it at this instant.
    case ended(Date)

    /// The timing of what is public, or `nil` when nothing is, or it has no dates that matter.
    public init?(of record: DedicationRecord, at instant: Date) {
        guard let schedule = record.publicContent?.schedule else {
            return nil
        }
        switch (schedule.window(at: instant), schedule.startDate, schedule.endDate) {
        case (.upcoming, let start?, _): self = .startsAt(start)
        case (.current, _, let end?): self = .endsAt(end)
        case (.expired, _, let end?): self = .ended(end)
        default: return nil
        }
    }
}

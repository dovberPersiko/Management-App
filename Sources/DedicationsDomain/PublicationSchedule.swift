import Foundation

/// The optional period in which published content is displayed.
///
/// Dates are instants in UTC. The start is inclusive and the end is exclusive.
public struct PublicationSchedule: Codable, Equatable, Sendable {
    /// Where an instant falls relative to a schedule.
    public enum Window: Equatable, Sendable {
        /// The start has not arrived.
        case upcoming
        /// The content is inside its display period.
        case current
        /// The end has passed.
        case expired
    }

    /// A schedule with no start and no end.
    public static let permanent = PublicationSchedule()

    /// First instant at which the content is displayed, or `nil` for immediately.
    public let startDate: Date?
    /// First instant at which the content is no longer displayed, or `nil` for never.
    public let endDate: Date?

    private init() {
        startDate = nil
        endDate = nil
    }

    /// Creates a schedule whose end, when both dates exist, is later than its start.
    public init(startDate: Date?, endDate: Date?) throws {
        if let startDate, let endDate, startDate >= endDate {
            throw DomainValidationError.invalidSchedule(startDate: startDate, endDate: endDate)
        }
        self.startDate = startDate
        self.endDate = endDate
    }

    /// Decodes and validates a schedule.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            startDate: container.decodeIfPresent(Date.self, forKey: .startDate),
            endDate: container.decodeIfPresent(Date.self, forKey: .endDate)
        )
    }

    /// Where `instant` falls relative to this schedule.
    public func window(at instant: Date) -> Window {
        if let startDate, instant < startDate {
            return .upcoming
        }
        if let endDate, instant >= endDate {
            return .expired
        }
        return .current
    }
}

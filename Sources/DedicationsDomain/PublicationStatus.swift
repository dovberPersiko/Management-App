/// The stored publication state of a dedication.
///
/// "Scheduled" and "expired" are not stored. They follow from `PublicationSchedule`, so nothing
/// has to run on a timer.
public enum PublicationStatus: String, Codable, CaseIterable, Sendable {
    /// Not published yet, or restored from the archive.
    case draft
    /// A published version is public.
    case published
    /// Withdrawn from the public after having been published.
    case unpublished
    /// Retired and kept for reference.
    case archived

    /// Whether a dedication in this state may move to `next`.
    ///
    /// Publishing a published dedication is allowed: it replaces the public version with the
    /// current draft. Editing a draft never changes the status.
    public func canTransition(to next: PublicationStatus) -> Bool {
        switch (self, next) {
        case (.draft, .published), (.draft, .archived),
            (.published, .published), (.published, .unpublished), (.published, .archived),
            (.unpublished, .published), (.unpublished, .archived),
            (.archived, .draft):
            true
        default:
            false
        }
    }
}

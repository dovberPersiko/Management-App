import DedicationsDomain
import Foundation

/// What the dedication editor holds. Comparing two of them tells whether anything changed.
public struct DedicationForm: Equatable, Sendable {
    /// The chosen type.
    public var typeID: DedicationTypeID?
    /// One entry for each language of the application, the default language first.
    public var translations: [DedicationTranslationForm]
    /// Whether the dedication is featured.
    public var isFeatured: Bool
    /// Where it is shown.
    public var placements: Set<DedicationPlacement>
    /// When it starts being shown, or `nil` for immediately.
    public var startDate: Date?
    /// When it stops being shown, or `nil` for never.
    public var endDate: Date?

    /// The fields for a stored version, or empty ones for a new dedication.
    public init(application: Application, content: DedicationContent?) {
        let languages =
            [application.defaultLanguage]
            + application.supportedLanguages.filter { $0 != application.defaultLanguage }
        typeID = content?.typeId
        translations = languages.map { language in
            let stored = content?.translations[language]
            return DedicationTranslationForm(
                language: language,
                title: stored?.title ?? "",
                name: stored?.name ?? "",
                details: stored?.description ?? ""
            )
        }
        isFeatured = content?.isFeatured ?? false
        placements = content?.placements ?? [.dedicationsScreen]
        startDate = content?.schedule.startDate
        endDate = content?.schedule.endDate
    }
}

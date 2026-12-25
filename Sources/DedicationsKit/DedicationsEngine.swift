import DedicationsDomain
import Foundation

/// Decides what a client app shows. It only computes, from the content and the time given.
public enum DedicationsEngine {
    /// The dedications for `placement` at `date`, for a reader of `language`.
    public static func selection(
        from content: PublishedContent,
        placement: DedicationPlacement,
        language: LanguageIdentifier,
        at date: Date
    ) -> DedicationSelection {
        let application = content.application
        var featured: [DisplayedDedication] = []
        var regular: [DisplayedDedication] = []
        var changes: [Date] = []

        let ordered = content.dedications
            .filter { $0.placements.contains(placement) }
            .sorted { ($0.sortOrder, $0.id.value) < ($1.sortOrder, $1.id.value) }
        for dedication in ordered {
            guard
                let text = DedicationText(
                    entries: dedication.translations.mapValues {
                        ($0.title, $0.name, $0.description)
                    },
                    typeTitles: dedication.typeTitles,
                    requested: language,
                    default: application.defaultLanguage,
                    presentation: application.presentation
                )
            else {
                continue
            }
            // The start is inclusive and the end is exclusive.
            if let start = dedication.startDate, date < start {
                changes.append(start)
                continue
            }
            if let end = dedication.endDate {
                guard date < end else {
                    continue
                }
                changes.append(end)
            }

            let shown = DisplayedDedication(
                id: dedication.id, typeID: dedication.typeId, text: text)
            let limit = application.presentation.featuredLimit ?? Int.max
            if dedication.isFeatured, featured.count < limit {
                featured.append(shown)
            } else {
                regular.append(shown)
            }
        }

        return DedicationSelection(
            featured: featured, regular: regular, nextChange: changes.min())
    }
}

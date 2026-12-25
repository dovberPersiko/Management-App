import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// The fields that are written. Audit dates, counters and revisions are added by the writer.
enum FirestoreDocumentData {
    static func application(_ application: Application) -> [String: Any] {
        [
            "name": application.name,
            "bundleIdentifier": application.bundleIdentifier,
            "supportedLanguages": application.supportedLanguages.map(\.value),
            "defaultLanguage": application.defaultLanguage.value,
            "isActive": application.isActive,
            "presentation": presentation(application.presentation),
        ]
    }

    static func publishedApplication(_ application: Application) -> [String: Any] {
        [
            "schemaVersion": FirestoreSchema.publishedVersion,
            "supportedLanguages": application.supportedLanguages.map(\.value),
            "defaultLanguage": application.defaultLanguage.value,
            "presentation": presentation(application.presentation),
            "revision": FieldValue.serverTimestamp(),
        ]
    }

    static func content(_ content: DedicationContent) -> [String: Any] {
        var data: [String: Any] = [
            "typeId": content.typeId.value,
            "translations": translations(content.translations),
            "isFeatured": content.isFeatured,
            "placements": content.placements.map(\.rawValue).sorted(),
        ]
        data["startDate"] = content.schedule.startDate.map(Timestamp.init(date:))
        data["endDate"] = content.schedule.endDate.map(Timestamp.init(date:))
        return data
    }

    /// The public copy of a stored `published` map. The stored values are passed through as
    /// they are, because the rules require the two to be identical.
    static func publishedDedication(
        _ storedContent: [String: Any],
        sortOrder: Int
    ) -> [String: Any] {
        var data = storedContent
        data["schemaVersion"] = FirestoreSchema.publishedVersion
        data["sortOrder"] = sortOrder
        data["publishedAt"] = FieldValue.serverTimestamp()
        return data
    }

    static func dedicationType(_ dedicationType: DedicationType) -> [String: Any] {
        [
            "localizedTitles": localizedStrings(dedicationType.localizedTitles),
            "sortOrder": dedicationType.sortOrder,
            "isActive": dedicationType.isActive,
        ]
    }

    static func publishedDedicationType(_ dedicationType: DedicationType) -> [String: Any] {
        [
            "schemaVersion": FirestoreSchema.publishedVersion,
            "localizedTitles": localizedStrings(dedicationType.localizedTitles),
            "sortOrder": dedicationType.sortOrder,
        ]
    }

    static func publishedCatalog() -> [String: Any] {
        [
            "schemaVersion": FirestoreSchema.publishedVersion,
            "revision": FieldValue.serverTimestamp(),
        ]
    }

    private static func presentation(_ settings: PresentationSettings) -> [String: Any] {
        var data: [String: Any] = [
            "showsTypeTitle": settings.showsTypeTitle,
            "showsDescription": settings.showsDescription,
        ]
        data["featuredLimit"] = settings.featuredLimit
        return data
    }

    private static func translations(
        _ values: [LanguageIdentifier: DedicationTranslation]
    ) -> [String: [String: Any]] {
        values.reduce(into: [:]) { result, item in
            var translation: [String: Any] = [
                "title": item.value.title,
                "name": item.value.name,
            ]
            translation["description"] = item.value.description
            result[item.key.value] = translation
        }
    }

    private static func localizedStrings(
        _ values: [LanguageIdentifier: String]
    ) -> [String: String] {
        values.reduce(into: [:]) { result, item in
            result[item.key.value] = item.value
        }
    }
}

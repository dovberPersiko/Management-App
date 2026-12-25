import DedicationsDomain
@preconcurrency import FirebaseFirestore

enum FirestoreDocumentData {
    static func administrativeApplication(
        _ application: Application,
        createdAt: Any,
        activeDedicationCount: Int,
        featuredDedicationCount: Int
    ) -> [String: Any] {
        [
            "name": application.name,
            "bundleIdentifier": application.bundleIdentifier,
            "supportedLanguages": application.supportedLanguages.map(\.value),
            "defaultLanguage": application.defaultLanguage.value,
            "isActive": application.isActive,
            "activeDedicationCount": activeDedicationCount,
            "featuredDedicationCount": featuredDedicationCount,
            "createdAt": createdAt,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
    }

    static func administrativeApplicationUpdate(
        _ application: Application
    ) -> [String: Any] {
        [
            "name": application.name,
            "bundleIdentifier": application.bundleIdentifier,
            "supportedLanguages": application.supportedLanguages.map(\.value),
            "defaultLanguage": application.defaultLanguage.value,
            "isActive": application.isActive,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
    }

    static func publishedApplication(_ application: Application) -> [String: Any] {
        [
            "schemaVersion": FirestoreSchema.publishedVersion,
            "supportedLanguages": application.supportedLanguages.map(\.value),
            "defaultLanguage": application.defaultLanguage.value,
            "publishedAt": FieldValue.serverTimestamp(),
        ]
    }

    static func administrativeDedication(
        _ dedication: Dedication,
        createdAt: Any
    ) -> [String: Any] {
        var data: [String: Any] = [
            "typeId": dedication.typeId.value,
            "translations": translations(dedication.translations),
            "isFeatured": dedication.isFeatured,
            "placements": dedication.placements.map(\.rawValue).sorted(),
            "isActive": dedication.isActive,
            "sortOrder": dedication.sortOrder,
            "createdAt": createdAt,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
        data["startDate"] = dedication.startDate.map(Timestamp.init(date:))
        data["endDate"] = dedication.endDate.map(Timestamp.init(date:))
        return data
    }

    static func publishedDedication(
        _ dedication: Dedication,
        dedicationType: DedicationType
    ) -> [String: Any] {
        var data: [String: Any] = [
            "schemaVersion": FirestoreSchema.publishedVersion,
            "typeId": dedication.typeId.value,
            "typeTitles": localizedStrings(dedicationType.localizedTitles),
            "translations": translations(dedication.translations),
            "isFeatured": dedication.isFeatured,
            "placements": dedication.placements.map(\.rawValue).sorted(),
            "sortOrder": dedication.sortOrder,
            "publishedAt": FieldValue.serverTimestamp(),
        ]
        data["startDate"] = dedication.startDate.map(Timestamp.init(date:))
        data["endDate"] = dedication.endDate.map(Timestamp.init(date:))
        return data
    }

    static func dedicationType(
        _ dedicationType: DedicationType,
        createdAt: Any
    ) -> [String: Any] {
        [
            "localizedTitles": localizedStrings(dedicationType.localizedTitles),
            "sortOrder": dedicationType.sortOrder,
            "isActive": dedicationType.isActive,
            "createdAt": createdAt,
            "updatedAt": FieldValue.serverTimestamp(),
        ]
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

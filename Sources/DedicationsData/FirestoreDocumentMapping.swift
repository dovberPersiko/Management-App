import DedicationsDomain

enum FirestoreDocumentMapping {
    static func translations(
        from values: [LanguageIdentifier: DedicationTranslation]
    ) -> [String: DedicationTranslationDocument] {
        values.reduce(into: [:]) { result, item in
            result[item.key.value] = DedicationTranslationDocument(translation: item.value)
        }
    }

    static func domainTranslations(
        from documents: [String: DedicationTranslationDocument]
    ) throws -> [LanguageIdentifier: DedicationTranslation] {
        var values: [LanguageIdentifier: DedicationTranslation] = [:]
        for (tag, document) in documents {
            let language = try LanguageIdentifier(tag)
            guard values.updateValue(try document.domainValue(), forKey: language) == nil else {
                throw FirestoreSchemaError.duplicateLanguage(language.value)
            }
        }
        return values
    }

    static func localizedStrings(
        from values: [LanguageIdentifier: String]
    ) -> [String: String] {
        values.reduce(into: [:]) { result, item in
            result[item.key.value] = item.value
        }
    }

    static func domainLocalizedStrings(
        from documents: [String: String]
    ) throws -> [LanguageIdentifier: String] {
        var values: [LanguageIdentifier: String] = [:]
        for (tag, value) in documents {
            let language = try LanguageIdentifier(tag)
            guard values.updateValue(value, forKey: language) == nil else {
                throw FirestoreSchemaError.duplicateLanguage(language.value)
            }
        }
        return values
    }
}

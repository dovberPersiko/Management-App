/// Converts between language-keyed dictionaries and their JSON object form.
enum LanguageKeyed {
    /// Normalizes each key, rejecting two tags that name the same language.
    static func decode<Value>(_ encoded: [String: Value]) throws -> [LanguageIdentifier: Value] {
        var values: [LanguageIdentifier: Value] = [:]
        for (tag, value) in encoded {
            let language = try LanguageIdentifier(tag)
            guard values.updateValue(value, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }
        return values
    }

    static func encode<Value>(_ values: [LanguageIdentifier: Value]) -> [String: Value] {
        values.reduce(into: [String: Value]()) { result, item in
            result[item.key.value] = item.value
        }
    }
}

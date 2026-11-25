/// A normalized, well-formed BCP 47 language identifier.
public struct LanguageIdentifier: Codable, Hashable, Comparable, Sendable {
    /// Maximum length accepted by the Firestore document contract.
    public static let maximumLength = 35

    /// The normalized language tag, such as `en-US` or `zh-Hant-TW`.
    public let value: String

    /// Creates and normalizes a BCP 47 language identifier.
    public init(_ value: String) throws {
        guard
            value.count <= Self.maximumLength,
            let normalizedValue = Self.normalized(value)
        else {
            throw DomainValidationError.invalidLanguageIdentifier(value)
        }
        self.value = normalizedValue
    }

    /// Decodes and validates a BCP 47 language identifier.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(container.decode(String.self))
    }

    /// Encodes the identifier as its normalized string representation.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    /// Orders language identifiers by normalized tag.
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.value < rhs.value
    }

    private static func normalized(_ value: String) -> String? {
        let lowercasedValue = value.lowercased()
        if let grandfathered = grandfatheredTags[lowercasedValue] {
            return grandfathered
        }

        let subtags = value.split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard !subtags.isEmpty, subtags.allSatisfy({ !$0.isEmpty && isASCIIAlphanumeric($0) })
        else {
            return nil
        }

        if subtags[0].lowercased() == "x" {
            guard subtags.count > 1, subtags.dropFirst().allSatisfy({ isValidPrivateUse($0) })
            else {
                return nil
            }
            return subtags.map { $0.lowercased() }.joined(separator: "-")
        }

        var index = 0
        var normalizedSubtags: [String] = []
        let language = subtags[index]
        guard isValidLanguage(language) else {
            return nil
        }
        normalizedSubtags.append(language.lowercased())
        index += 1

        if language.count <= 3 {
            var extlangCount = 0
            while index < subtags.count, extlangCount < 3, isAlpha(subtags[index], lengths: 3...3) {
                normalizedSubtags.append(subtags[index].lowercased())
                index += 1
                extlangCount += 1
            }
        }

        if index < subtags.count, isAlpha(subtags[index], lengths: 4...4) {
            normalizedSubtags.append(titlecased(subtags[index]))
            index += 1
        }

        if index < subtags.count, isValidRegion(subtags[index]) {
            normalizedSubtags.append(subtags[index].uppercased())
            index += 1
        }

        var variants: Set<String> = []
        while index < subtags.count, isValidVariant(subtags[index]) {
            let variant = subtags[index].lowercased()
            guard variants.insert(variant).inserted else {
                return nil
            }
            normalizedSubtags.append(variant)
            index += 1
        }

        var extensionSingletons: Set<String> = []
        while index < subtags.count, isExtensionSingleton(subtags[index]) {
            let singleton = subtags[index].lowercased()
            guard extensionSingletons.insert(singleton).inserted else {
                return nil
            }
            normalizedSubtags.append(singleton)
            index += 1

            let extensionStart = index
            while index < subtags.count, isValidExtensionSubtag(subtags[index]) {
                normalizedSubtags.append(subtags[index].lowercased())
                index += 1
            }
            guard index > extensionStart else {
                return nil
            }
        }

        if index < subtags.count, subtags[index].lowercased() == "x" {
            normalizedSubtags.append("x")
            index += 1
            let privateUseStart = index
            while index < subtags.count, isValidPrivateUse(subtags[index]) {
                normalizedSubtags.append(subtags[index].lowercased())
                index += 1
            }
            guard index > privateUseStart else {
                return nil
            }
        }

        guard index == subtags.count else {
            return nil
        }
        return normalizedSubtags.joined(separator: "-")
    }

    private static func isValidLanguage(_ value: String) -> Bool {
        isAlpha(value, lengths: 2...3)
            || isAlpha(value, lengths: 4...4)
            || isAlpha(value, lengths: 5...8)
    }

    private static func isValidRegion(_ value: String) -> Bool {
        isAlpha(value, lengths: 2...2) || isNumeric(value, lengths: 3...3)
    }

    private static func isValidVariant(_ value: String) -> Bool {
        if isASCIIAlphanumeric(value), 5...8 ~= value.count {
            return true
        }
        return value.count == 4 && value.first?.isNumber == true && isASCIIAlphanumeric(value)
    }

    private static func isExtensionSingleton(_ value: String) -> Bool {
        value.count == 1 && value.lowercased() != "x" && isASCIIAlphanumeric(value)
    }

    private static func isValidExtensionSubtag(_ value: String) -> Bool {
        2...8 ~= value.count && isASCIIAlphanumeric(value)
    }

    private static func isValidPrivateUse(_ value: String) -> Bool {
        1...8 ~= value.count && isASCIIAlphanumeric(value)
    }

    private static func isAlpha(_ value: String, lengths: ClosedRange<Int>) -> Bool {
        lengths ~= value.count && value.allSatisfy { $0.isASCII && $0.isLetter }
    }

    private static func isNumeric(_ value: String, lengths: ClosedRange<Int>) -> Bool {
        lengths ~= value.count && value.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private static func isASCIIAlphanumeric(_ value: String) -> Bool {
        value.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private static func titlecased(_ value: String) -> String {
        value.prefix(1).uppercased() + value.dropFirst().lowercased()
    }

    private static let grandfatheredTags: [String: String] = {
        let tags = [
            "art-lojban", "cel-gaulish", "en-GB-oed", "i-ami", "i-bnn", "i-default",
            "i-enochian", "i-hak", "i-klingon", "i-lux", "i-mingo", "i-navajo", "i-pwn",
            "i-tao", "i-tay", "i-tsu", "no-bok", "no-nyn", "sgn-BE-FR", "sgn-BE-NL",
            "sgn-CH-DE", "zh-guoyu", "zh-hakka", "zh-min", "zh-min-nan", "zh-xiang",
        ]
        return Dictionary(uniqueKeysWithValues: tags.map { ($0.lowercased(), $0) })
    }()
}

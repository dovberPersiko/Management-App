import Foundation

enum DomainValidation {
    static let maximumLanguageCount = 5

    static func validateIdentifier(_ value: String, field: String) throws {
        let allowedCharacters = CharacterSet.alphanumerics.union(
            CharacterSet(charactersIn: "-_.")
        )
        let scalars = value.unicodeScalars

        guard
            1...128 ~= scalars.count,
            let first = scalars.first,
            first.isASCII,
            CharacterSet.alphanumerics.contains(first),
            scalars.allSatisfy({ $0.isASCII && allowedCharacters.contains($0) })
        else {
            throw DomainValidationError.invalidIdentifier(field: field, value: value)
        }
    }

    static func validateLanguageCount(_ actual: Int, field: String) throws {
        guard actual <= maximumLanguageCount else {
            throw DomainValidationError.tooManyLanguages(
                field: field,
                maximum: maximumLanguageCount,
                actual: actual
            )
        }
    }

    static func requireNonBlank(_ value: String, field: String) throws {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DomainValidationError.emptyValue(field: field)
        }
    }

    static func requireBoundedNonBlank(
        _ value: String,
        maximumLength: Int,
        field: String
    ) throws {
        try requireNonBlank(value, field: field)
        // Security Rules count UTF-16 code units, so a Hebrew letter with vowel points counts
        // as several. Counting characters here would accept text the backend refuses.
        guard value.utf16.count <= maximumLength else {
            throw DomainValidationError.valueTooLong(
                field: field,
                maximum: maximumLength,
                actual: value.utf16.count
            )
        }
    }

    static func validateBundleIdentifier(_ value: String, maximumLength: Int) throws {
        guard value.count <= maximumLength else {
            throw DomainValidationError.valueTooLong(
                field: "application.bundleIdentifier",
                maximum: maximumLength,
                actual: value.count
            )
        }
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        let isValid =
            components.count >= 2
            && components.allSatisfy { component in
                guard
                    !component.isEmpty,
                    component.first != "-",
                    component.last != "-"
                else {
                    return false
                }

                return component.allSatisfy { character in
                    character.isASCII
                        && (character.isLetter || character.isNumber || character == "-")
                }
            }

        guard isValid else {
            throw DomainValidationError.invalidBundleIdentifier(value)
        }
    }

    static func validateAuditDates(createdAt: Date, updatedAt: Date) throws {
        guard createdAt <= updatedAt else {
            throw DomainValidationError.invalidAuditDates(
                createdAt: createdAt,
                updatedAt: updatedAt
            )
        }
    }

    static func validateSortOrder(_ sortOrder: Int) throws {
        guard sortOrder >= 0 else {
            throw DomainValidationError.negativeSortOrder(sortOrder)
        }
    }
}

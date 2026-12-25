/// Which language's text a reader sees, the same way in the administrator's preview and in client
/// apps: the requested language, then the ones it is a form of (`zh-Hant-TW`, then `zh-Hant`,
/// then `zh`), then the application's default.
public enum LanguageFallback {
    /// The language to show out of `available`, or `nil` when none of them has text.
    public static func language(
        requested: LanguageIdentifier,
        default defaultLanguage: LanguageIdentifier,
        available: some Sequence<LanguageIdentifier>
    ) -> LanguageIdentifier? {
        let present = Set(available)
        let subtags = requested.value.split(separator: "-")
        let broader = stride(from: subtags.count - 1, to: 0, by: -1).compactMap {
            try? LanguageIdentifier(subtags.prefix($0).joined(separator: "-"))
        }
        return ([requested] + broader + [defaultLanguage]).first(where: present.contains)
    }
}

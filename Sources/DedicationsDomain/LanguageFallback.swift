/// Which language's text a reader sees, the same way in the administrator's preview and in client
/// apps: the requested language, then its base language (`en-US` to `en`), then the
/// application's default.
public enum LanguageFallback {
    /// The language to show out of `available`, or `nil` when none of the three has text.
    public static func language(
        requested: LanguageIdentifier,
        default defaultLanguage: LanguageIdentifier,
        available: some Sequence<LanguageIdentifier>
    ) -> LanguageIdentifier? {
        let present = Set(available)
        let base = requested.value.split(separator: "-").first
            .flatMap { try? LanguageIdentifier(String($0)) }
        return [requested, base, defaultLanguage]
            .compactMap(\.self)
            .first(where: present.contains)
    }
}

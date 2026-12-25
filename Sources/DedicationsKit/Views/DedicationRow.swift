#if canImport(SwiftUI)
    import DedicationsDomain
    import SwiftUI

    /// One dedication, in the current style, in the direction of its own language.
    public struct DedicationRow: View {
        private let configuration: DedicationRowConfiguration
        private let forcedDirection: LayoutDirection?

        @Environment(\.dedicationRowStyle) private var style

        /// Creates a row for one of a selection's dedications.
        public init(_ dedication: DisplayedDedication, isFeatured: Bool = false) {
            self.init(text: dedication.text, isFeatured: isFeatured)
        }

        /// Creates a row for a text, for previews. `layoutDirection` overrides the language's.
        public init(
            text: DedicationText,
            isFeatured: Bool,
            layoutDirection: LayoutDirection? = nil
        ) {
            configuration = DedicationRowConfiguration(text: text, isFeatured: isFeatured)
            forcedDirection = layoutDirection
        }

        /// The view.
        public var body: some View {
            let text = configuration.text

            // A style is chosen at run time, so its view type has to be erased.
            erased(style)
                .environment(
                    \.layoutDirection,
                    forcedDirection ?? (text.isRightToLeft ? .rightToLeft : .leftToRight)
                )
                .environment(\.locale, Locale(identifier: text.language.value))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: text.spokenSentence))
        }

        private func erased(_ style: some DedicationRowStyle) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
    }
#endif

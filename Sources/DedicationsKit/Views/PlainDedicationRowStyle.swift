#if canImport(SwiftUI)
    import SwiftUI

    /// Centered text in the app's own colors, larger when featured. The default.
    public struct PlainDedicationRowStyle: DedicationRowStyle {
        /// Creates the style.
        public init() {}

        /// Draws the text in a column.
        public func makeBody(configuration: DedicationRowConfiguration) -> some View {
            let text = configuration.text
            let isFeatured = configuration.isFeatured

            VStack {
                if let typeTitle = text.typeTitle {
                    Text(verbatim: typeTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(verbatim: text.title)
                    .font(isFeatured ? .title3 : .subheadline)
                Text(verbatim: text.name)
                    .font(isFeatured ? .largeTitle : .headline)
                    .bold()
                if let details = text.details {
                    Text(verbatim: details)
                        .font(isFeatured ? .body : .footnote)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    extension DedicationRowStyle where Self == PlainDedicationRowStyle {
        /// Centered text without a background.
        public static var plain: PlainDedicationRowStyle { PlainDedicationRowStyle() }
    }
#endif

#if canImport(SwiftUI)
    import SwiftUI

    /// Leading text on a rounded card, with a tinted edge when featured.
    public struct CardDedicationRowStyle: DedicationRowStyle {
        /// Creates the style.
        public init() {}

        /// Draws the text on a card.
        public func makeBody(configuration: DedicationRowConfiguration) -> some View {
            let text = configuration.text

            VStack(alignment: .leading) {
                if let typeTitle = text.typeTitle {
                    Text(verbatim: typeTitle)
                        .font(.caption)
                        .bold()
                        .foregroundStyle(.tint)
                }
                Text(verbatim: text.name)
                    .font(configuration.isFeatured ? .title : .headline)
                Text(verbatim: text.title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let details = text.details {
                    Text(verbatim: details)
                        .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.quaternary, in: .rect(cornerRadius: 16))
            .overlay {
                if configuration.isFeatured {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2)
                }
            }
        }
    }

    extension DedicationRowStyle where Self == CardDedicationRowStyle {
        /// Leading text on a rounded card.
        public static var card: CardDedicationRowStyle { CardDedicationRowStyle() }
    }
#endif

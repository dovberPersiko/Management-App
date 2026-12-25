#if canImport(SwiftUI)
    import DedicationsDomain
    import SwiftUI

    /// What a style draws.
    public struct DedicationRowConfiguration: Sendable {
        /// The text, already in the reader's language.
        public let text: DedicationText
        /// Whether to draw it prominently.
        public let isFeatured: Bool
    }

    /// How a dedication looks. Apply one with `dedicationRowStyle(_:)`.
    ///
    /// The row sets the direction and the VoiceOver label itself, so a style only lays out text.
    public protocol DedicationRowStyle: Sendable {
        /// The drawn view.
        associatedtype Body: View

        /// Draws one dedication.
        @MainActor @ViewBuilder
        func makeBody(configuration: DedicationRowConfiguration) -> Body
    }

    extension EnvironmentValues {
        @Entry var dedicationRowStyle: any DedicationRowStyle = PlainDedicationRowStyle()
    }

    extension View {
        /// Draws the dedications inside this view with `style`.
        public func dedicationRowStyle(_ style: some DedicationRowStyle) -> some View {
            environment(\.dedicationRowStyle, style)
        }
    }
#endif

#if canImport(UIKit) && canImport(SwiftUI)
    import DedicationsDomain
    import SwiftUI
    import UIKit

    /// The Kit's list for UIKit apps.
    public final class DedicationsViewController: UIHostingController<DedicationsScreen> {
        /// Creates a controller for one placement, drawn with `style`.
        public init(
            client: DedicationsClient,
            placement: DedicationPlacement,
            style: any DedicationRowStyle = PlainDedicationRowStyle()
        ) {
            super.init(
                rootView: DedicationsScreen(client: client, placement: placement, style: style))
        }

        /// Not supported: the controller needs a client.
        @available(*, unavailable)
        public required init?(coder: NSCoder) {
            fatalError("DedicationsViewController is created in code.")
        }
    }

    /// The root view of `DedicationsViewController`.
    public struct DedicationsScreen: View {
        let client: DedicationsClient
        let placement: DedicationPlacement
        let style: any DedicationRowStyle

        /// The view.
        public var body: some View {
            DedicationsContainer(client: client, placement: placement)
                .environment(\.dedicationRowStyle, style)
        }
    }
#endif

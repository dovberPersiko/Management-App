#if canImport(SwiftUI)
    import SwiftUI

    /// The featured dedications, one under another.
    public struct FeaturedDedicationsView: View {
        private let dedications: [DisplayedDedication]

        /// Creates the view from a selection's featured dedications.
        public init(_ dedications: [DisplayedDedication]) {
            self.dedications = dedications
        }

        /// The view.
        public var body: some View {
            VStack {
                ForEach(dedications) { dedication in
                    DedicationRow(dedication, isFeatured: true)
                }
            }
        }
    }
#endif

#if canImport(SwiftUI)
    import SwiftUI

    /// A scrolling list: the featured dedications first, then the others.
    public struct DedicationsListView: View {
        private let selection: DedicationSelection

        /// Creates the list from a selection.
        public init(_ selection: DedicationSelection) {
            self.selection = selection
        }

        /// The view.
        public var body: some View {
            ScrollView {
                LazyVStack {
                    FeaturedDedicationsView(selection.featured)
                    ForEach(selection.regular) { dedication in
                        DedicationRow(dedication)
                    }
                }
                .padding()
            }
        }
    }
#endif

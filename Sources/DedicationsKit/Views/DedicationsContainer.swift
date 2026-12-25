#if canImport(SwiftUI)
    import DedicationsDomain
    import SwiftUI

    /// Loads, refreshes and follows the dedications of one placement, and shows them with the
    /// app's own view or the Kit's.
    public struct DedicationsContainer<Content: View, Empty: View>: View {
        @State private var model: DedicationsModel
        @Environment(\.scenePhase) private var scenePhase

        private let content: (DedicationSelection) -> Content
        private let empty: Empty

        /// Creates a container with views for the dedications and for having none.
        public init(
            client: DedicationsClient,
            placement: DedicationPlacement,
            @ViewBuilder content: @escaping (DedicationSelection) -> Content,
            @ViewBuilder empty: () -> Empty
        ) {
            _model = State(
                initialValue: DedicationsModel(client: client, placement: placement))
            self.content = content
            self.empty = empty()
        }

        /// The view.
        public var body: some View {
            // A stack and not a group, so that the tasks do not restart when the state changes.
            ZStack {
                if !model.selection.isEmpty {
                    content(model.selection)
                } else if model.isLoading {
                    ProgressView()
                } else {
                    empty
                }
            }
            .task { await model.follow() }
            .task { await model.keepRefreshing() }
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    Task { await model.refresh() }
                }
            }
        }
    }

    extension DedicationsContainer where Content == DedicationsListView, Empty == EmptyView {
        /// Creates a container with the Kit's list, which shows nothing when there is nothing.
        public init(client: DedicationsClient, placement: DedicationPlacement) {
            self.init(client: client, placement: placement) {
                DedicationsListView($0)
            } empty: {
                EmptyView()
            }
        }
    }
#endif

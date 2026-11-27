import DedicationsDomain
import SwiftUI

struct ApplicationsListView: View {
    @State private var viewModel: ApplicationsListViewModel
    @State private var path: [AdminRoute] = []

    init(viewModel: ApplicationsListViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("applications.title")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        NavigationLink(value: AdminRoute.newApplication) {
                            Label("applications.add", systemImage: "plus")
                        }
                    }
                }
                .navigationDestination(for: AdminRoute.self, destination: destination(for:))
        }
        .task {
            guard case .loading = viewModel.state else {
                return
            }
            await viewModel.load()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            AdminLoadingStateView(title: "applications.loading")
        case .empty:
            AdminEmptyStateView(
                title: "applications.empty.title",
                systemImage: "square.grid.2x2",
                description: "applications.empty.description",
                actionTitle: "applications.add"
            ) {
                path.append(.newApplication)
            }
        case let .content(applications):
            List(applications) { application in
                NavigationLink(value: AdminRoute.applicationDetails(application.id)) {
                    ApplicationRowView(application: application)
                }
            }
            .refreshable {
                await viewModel.load()
            }
        case let .failure(message):
            AdminErrorStateView(message: message) {
                Task {
                    await viewModel.load()
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for route: AdminRoute) -> some View {
        switch route {
        case .newApplication:
            ApplicationDetailsView(application: nil)
        case let .applicationDetails(id):
            ApplicationDetailsView(application: application(id: id))
        case let .dedicationEditor(applicationID):
            DedicationEditorView(applicationID: applicationID)
        }
    }

    private func application(id: ApplicationID) -> Application? {
        guard case let .content(applications) = viewModel.state else {
            return nil
        }
        return applications.first { $0.id == id }
    }
}

#if DEBUG
    #Preview("Applications — English") {
        ApplicationsListView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .content(PreviewFixtures.applications)
            )
        )
    }

    #Preview("Applications — Hebrew RTL") {
        ApplicationsListView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .content(PreviewFixtures.applications)
            )
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
    }

    #Preview("Applications — Dark, Large Text") {
        ApplicationsListView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .empty
            )
        )
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
    }
#endif

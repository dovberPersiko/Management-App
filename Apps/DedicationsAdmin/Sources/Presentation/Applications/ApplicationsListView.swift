import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct ApplicationsListView: View {
    @State private var viewModel: ApplicationsListViewModel
    @State private var path: [AdminRoute] = []
    @State private var editorDestination: ApplicationEditorDestination?
    @State private var dedicationDestination: DedicationEditorDestination?
    private let makeDedicationEditor: @MainActor (Application) -> DedicationEditorViewModel

    init(
        viewModel: ApplicationsListViewModel,
        makeDedicationEditor: @escaping @MainActor (Application) -> DedicationEditorViewModel
    ) {
        _viewModel = State(initialValue: viewModel)
        self.makeDedicationEditor = makeDedicationEditor
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack(path: $path) {
            ApplicationsListContentView(
                viewModel: viewModel,
                addApplication: addApplication,
                editApplication: editApplication,
                toggleActive: toggleActive
            )
            .navigationTitle("applications.title")
            .searchable(text: $viewModel.searchText, prompt: "applications.search")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("applications.add", systemImage: "plus", action: addApplication)
                }
            }
            .navigationDestination(for: AdminRoute.self, destination: destination(for:))
        }
        .sheet(item: $editorDestination) { destination in
            NavigationStack {
                ApplicationEditorView(
                    viewModel: viewModel.editorViewModel(
                        application: destination.application
                    ),
                    onSaved: applicationSaved
                )
            }
        }
        .sheet(item: $dedicationDestination, onDismiss: applicationSaved) { destination in
            NavigationStack {
                DedicationEditorView(viewModel: makeDedicationEditor(destination.application))
            }
        }
        .task {
            // On every visit, since dedications added or removed elsewhere change the counts.
            await viewModel.load()
        }
    }

    @ViewBuilder
    private func destination(for route: AdminRoute) -> some View {
        switch route {
        case let .applicationDetails(id):
            if let summary = applicationSummary(id: id) {
                ApplicationDetailsView(
                    summary: summary,
                    errorMessage: viewModel.actionErrorMessage,
                    isDeleting: viewModel.isDeleting,
                    editApplication: editApplication,
                    deleteApplication: { deleteApplication(id) },
                    addDedication: {
                        dedicationDestination = DedicationEditorDestination(
                            application: summary.application, record: nil)
                    }
                )
                .onAppear(perform: viewModel.clearActionError)
            } else {
                AdminErrorStateView(
                    message: String(localized: "application.error.notFound")
                ) {
                    path.removeAll()
                }
            }
        case .dedicationTrash:
            EmptyView()
        }
    }

    private func applicationSummary(id: ApplicationID) -> ApplicationSummary? {
        guard case let .content(summaries) = viewModel.state else {
            return nil
        }
        return summaries.first { $0.id == id }
    }

    private func addApplication() {
        editorDestination = ApplicationEditorDestination(application: nil)
    }

    private func editApplication(_ application: Application) {
        editorDestination = ApplicationEditorDestination(application: application)
    }

    private func toggleActive(_ id: ApplicationID) {
        Task {
            await viewModel.toggleActive(id: id)
        }
    }

    private func deleteApplication(_ id: ApplicationID) {
        Task {
            if await viewModel.delete(id: id) {
                path.removeAll()
            }
        }
    }

    private func applicationSaved() {
        Task {
            await viewModel.load()
        }
    }
}

#if DEBUG
    #Preview("Applications — English") {
        ApplicationsListView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .content(PreviewFixtures.applicationSummaries)
            ),
            makeDedicationEditor: {
                PreviewFixtures.dedicationsViewModel().editorViewModel(for: $0, record: nil)
            }
        )
    }

    #Preview("Applications — Hebrew RTL") {
        ApplicationsListView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .content(PreviewFixtures.applicationSummaries)
            ),
            makeDedicationEditor: {
                PreviewFixtures.dedicationsViewModel().editorViewModel(for: $0, record: nil)
            }
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
    }

    #Preview("Applications — Empty, Dark, Large Text") {
        ApplicationsListContentView(
            viewModel: ApplicationsListViewModel(
                repository: PreviewApplicationsRepository(),
                initialState: .empty
            ),
            addApplication: {},
            editApplication: { _ in },
            toggleActive: { _ in }
        )
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
    }
#endif

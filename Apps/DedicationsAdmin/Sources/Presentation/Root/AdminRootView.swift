import SwiftUI

struct AdminRootView: View {
    @State private var viewModel: AdminRootViewModel

    init(viewModel: AdminRootViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                viewModel.title,
                systemImage: "text.document",
                description: Text(viewModel.message)
            )
            .navigationTitle("Dedications")
        }
    }
}

#Preview {
    AdminRootView(viewModel: AdminRootViewModel())
}

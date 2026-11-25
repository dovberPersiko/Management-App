import SwiftUI

@main
struct DedicationsAdminApp: App {
    var body: some Scene {
        WindowGroup {
            AdminRootView(viewModel: AdminRootViewModel())
        }
    }
}

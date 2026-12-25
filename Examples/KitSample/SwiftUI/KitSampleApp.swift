import SwiftUI

@main
struct KitSampleApp: App {
    var body: some Scene {
        WindowGroup {
            SampleScreen(options: SampleOptions(defaults: .standard))
        }
    }
}

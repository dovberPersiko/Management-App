import SwiftUI

/// An empty application that hosts the Firebase repository tests on the iOS Simulator.
/// Firebase Authentication needs the keychain, which only hosted tests can use.
@main
struct FirebaseTestHostApp: App {
    var body: some Scene {
        WindowGroup {
            Text(verbatim: "Firebase test host")
        }
    }
}

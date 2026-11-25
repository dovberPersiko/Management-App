/// A supported location where a dedication can be displayed.
public enum DedicationPlacement: String, Codable, CaseIterable, Sendable {
    /// The application's custom splash screen.
    case splash
    /// The application's dedicated dedications screen.
    case dedicationsScreen
}

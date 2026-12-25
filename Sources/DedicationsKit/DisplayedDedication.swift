import DedicationsDomain

/// One dedication as it is to be shown now, in the reader's language.
public struct DisplayedDedication: Identifiable, Equatable, Sendable {
    /// The dedication's identifier.
    public let id: DedicationID
    /// The type, for apps that style types differently.
    public let typeID: DedicationTypeID
    /// The text to show.
    public let text: DedicationText
}

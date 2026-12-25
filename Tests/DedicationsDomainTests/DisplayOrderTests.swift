import Testing

@testable import DedicationsDomain

private let spacing = DisplayOrder.spacing

private func positions(
    moving id: String,
    after anchor: String?,
    in list: [(String, Int)]
) -> [String: Int] {
    DisplayOrder.positions(moving: id, after: anchor, in: list.map { (id: $0.0, position: $0.1) })
}

@Test
func appendingLeavesRoomAfterTheLastItem() {
    #expect(DisplayOrder.positionAtEnd(of: []) == 0)
    #expect(DisplayOrder.positionAtEnd(of: [0, spacing]) == 2 * spacing)
}

@Test
func movingChangesOnlyTheMovedItemWhileThereIsRoom() {
    let list = [("a", 1_000), ("b", 2_000), ("c", 3_000)]

    #expect(positions(moving: "c", after: nil, in: list) == ["c": 500])
    #expect(positions(moving: "c", after: "a", in: list) == ["c": 1_500])
    #expect(positions(moving: "a", after: "c", in: list) == ["a": 3_000 + spacing])
}

@Test
func movingWhereThereIsNoRoomRenumbersTheList() {
    let adjacent = [("a", 0), ("b", 1), ("c", 2)]

    #expect(positions(moving: "c", after: "a", in: adjacent) == ["c": spacing, "b": 2 * spacing])
    #expect(
        positions(moving: "c", after: nil, in: adjacent) == [
            "c": 0, "a": spacing, "b": 2 * spacing,
        ]
    )
}

@Test
func movingToTheSamePlaceChangesNothing() {
    let list = [("a", 0), ("b", spacing)]

    #expect(positions(moving: "a", after: nil, in: list).isEmpty)
    #expect(positions(moving: "b", after: "a", in: list).isEmpty)
    #expect(positions(moving: "a", after: "a", in: list).isEmpty)
    #expect(positions(moving: "missing", after: "a", in: list).isEmpty)
    #expect(positions(moving: "a", after: "missing", in: list).isEmpty)
}

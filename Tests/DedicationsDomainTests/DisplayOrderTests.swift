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
func makingRoomTouchesOnlyNearbyItems() {
    // Two adjacent items in the middle of a long list with room everywhere else.
    var list = (0..<100).map { ("item-\($0)", $0 * spacing) }
    list[51].1 = list[50].1 + 1

    let changes = positions(moving: "item-99", after: "item-50", in: list)

    #expect(changes.count == 2)
    #expect(isOrdered(list, after: changes, moving: "item-99", to: 51))
}

@Test
func aDenseRunIsSpreadWithinTheRepairLimit() {
    var list = (0..<100).map { ("item-\($0)", $0 * spacing) }
    for index in 50..<55 {
        list[index].1 = list[50].1 + index - 50
    }

    let changes = positions(moving: "item-0", after: "item-51", in: list)

    #expect(changes.count <= DisplayOrder.repairLimit)
    #expect(isOrdered(list, after: changes, moving: "item-0", to: 51))
}

@Test
func aLongDenseListIsRenumberedWhole() {
    let list = (0..<40).map { ("item-\($0)", $0) }

    let changes = positions(moving: "item-39", after: nil, in: list)

    #expect(changes.count > DisplayOrder.repairLimit)
    #expect(isOrdered(list, after: changes, moving: "item-39", to: 0))
}

/// Whether applying `changes` gives the list with `id` moved to `index`, in strict order.
private func isOrdered(
    _ list: [(String, Int)],
    after changes: [String: Int],
    moving id: String,
    to index: Int
) -> Bool {
    var expected = list.map(\.0).filter { $0 != id }
    expected.insert(id, at: index)
    let current = Dictionary(uniqueKeysWithValues: list)
    let result = expected.map { changes[$0] ?? current[$0] ?? -1 }
    return result.allSatisfy { $0 >= 0 } && zip(result, result.dropFirst()).allSatisfy(<)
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

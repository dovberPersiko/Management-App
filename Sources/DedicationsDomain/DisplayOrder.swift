/// Assigns display positions, spaced apart so that a move normally changes one record.
public enum DisplayOrder {
    /// Distance between neighbors after appending or renumbering.
    public static let spacing = 1_024

    /// The position after every existing one.
    public static func positionAtEnd(of positions: [Int]) -> Int {
        positions.max().map { $0 + spacing } ?? 0
    }

    /// The new positions needed to place `id` directly after `anchor`, or first when `anchor`
    /// is `nil`. `ordered` is the current list in display order and contains both.
    ///
    /// Only the moved item changes while there is room between its new neighbors. Otherwise the
    /// whole list is renumbered. Items whose position stays the same are not returned.
    public static func positions<ID: Hashable>(
        moving id: ID,
        after anchor: ID?,
        in ordered: [(id: ID, position: Int)]
    ) -> [ID: Int] {
        guard id != anchor, let current = ordered.firstIndex(where: { $0.id == id }) else {
            return [:]
        }
        var others = ordered
        let moved = others.remove(at: current)

        let index: Int
        if let anchor {
            guard let anchorIndex = others.firstIndex(where: { $0.id == anchor }) else {
                return [:]
            }
            index = anchorIndex + 1
        } else {
            index = 0
        }
        guard index != current else {
            return [:]
        }

        let previous = index > 0 ? others[index - 1].position : nil
        let next = index < others.count ? others[index].position : nil

        switch (previous, next) {
        case (let previous?, nil):
            return [id: previous + spacing]
        case (nil, let next?) where next > 0:
            return [id: next / 2]
        case (let previous?, let next?) where next - previous >= 2:
            return [id: previous + (next - previous) / 2]
        default:
            others.insert(moved, at: index)
            var changes: [ID: Int] = [:]
            for (offset, item) in others.enumerated() where item.position != offset * spacing {
                changes[item.id] = offset * spacing
            }
            return changes
        }
    }
}

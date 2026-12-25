/// Assigns display positions, spaced apart so that a move normally changes one record.
public enum DisplayOrder {
    /// Distance between neighbors after appending or renumbering.
    public static let spacing = 1_024

    /// The most items that are moved apart to make room, so that one transaction can do it.
    public static let repairLimit = 8

    /// The position after every existing one.
    public static func positionAtEnd(of positions: [Int]) -> Int {
        positions.max().map { $0 + spacing } ?? 0
    }

    /// The new positions needed to place `id` directly after `anchor`, or first when `anchor`
    /// is `nil`. `ordered` is the current list in display order and contains both.
    ///
    /// Only the moved item changes while there is room between its new neighbors. Otherwise the
    /// smallest run of at most `repairLimit` neighbors that has room around it is spread out, and
    /// only if there is none is the whole list renumbered. Items whose position stays the same
    /// are not returned.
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
            return spread(others, around: index)
        }
    }

    private static func spread<ID: Hashable>(
        _ ordered: [(id: ID, position: Int)],
        around index: Int
    ) -> [ID: Int] {
        for count in stride(from: 2, through: min(repairLimit, ordered.count), by: 1) {
            // Every run of `count` items that contains `index`.
            let starts = stride(
                from: max(0, index - count + 1), through: min(index, ordered.count - count), by: 1)
            for start in starts {
                let end = start + count
                guard
                    let positions = evenPositions(
                        count,
                        after: start > 0 ? ordered[start - 1].position : nil,
                        before: end < ordered.count ? ordered[end].position : nil
                    )
                else {
                    continue
                }
                return changes(of: ordered[start..<end], to: positions)
            }
        }
        return changes(of: ordered[...], to: ordered.indices.map { $0 * spacing })
    }

    /// `count` positions strictly between the two given ones, or `nil` when they do not fit.
    private static func evenPositions(_ count: Int, after lower: Int?, before upper: Int?) -> [Int]?
    {
        guard let upper else {
            let first = lower.map { $0 + spacing } ?? 0
            return (0..<count).map { first + $0 * spacing }
        }
        let low = lower ?? -1
        guard upper - low > count else {
            return nil
        }
        return (1...count).map { low + (upper - low) * $0 / (count + 1) }
    }

    private static func changes<ID: Hashable>(
        of items: ArraySlice<(id: ID, position: Int)>,
        to positions: [Int]
    ) -> [ID: Int] {
        var changes: [ID: Int] = [:]
        for (item, position) in zip(items, positions) where item.position != position {
            changes[item.id] = position
        }
        return changes
    }
}

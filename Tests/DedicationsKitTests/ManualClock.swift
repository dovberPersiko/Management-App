import Foundation

/// A clock that moves only when something waits on it, by exactly as long as was asked.
final class ManualClock: Sendable {
    private let state: LockedDate

    init(_ start: Date) {
        state = LockedDate(start)
    }

    func now() -> Date {
        state.date
    }

    func pause(_ duration: Duration) async throws {
        try Task.checkCancellation()
        state.advance(by: duration / .seconds(1))
        await Task.yield()
    }
}

private final class LockedDate: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date

    init(_ value: Date) {
        self.value = value
    }

    var date: Date {
        lock.withLock { value }
    }

    func advance(by seconds: TimeInterval) {
        lock.withLock { value = value.addingTimeInterval(seconds) }
    }
}

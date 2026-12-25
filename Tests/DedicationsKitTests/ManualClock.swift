import Foundation

/// A clock that stands still until the test moves it to the end of the pause that waits on it.
final class ManualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date
    private var waiting: (duration: Duration, continuation: CheckedContinuation<Void, Never>)?

    init(_ start: Date) {
        date = start
    }

    func now() -> Date {
        lock.withLock { date }
    }

    func pause(_ duration: Duration) async {
        await withCheckedContinuation { continuation in
            lock.withLock { waiting = (duration, continuation) }
        }
    }

    /// Waits until something pauses.
    func waitForPause() async {
        while lock.withLock({ waiting == nil }) {
            await Task.yield()
        }
    }

    /// Waits until something pauses, and lets it go on at the time it asked for.
    func finishPause() async {
        while true {
            let pause = lock.withLock {
                defer { waiting = nil }
                if let waiting {
                    date = date.addingTimeInterval(waiting.duration / .seconds(1))
                }
                return waiting
            }
            if let pause {
                pause.continuation.resume()
                return
            }
            await Task.yield()
        }
    }
}

@preconcurrency import FirebaseFirestore
import Foundation

/// The snapshot listeners that one repository has running.
final class FirestoreListeners: @unchecked Sendable {
    private let lock = NSLock()
    private var running = 0

    var count: Int {
        lock.withLock { running }
    }

    /// Emits the result of `query` now and after each change. The listener is removed when the
    /// iteration ends, including when its task is cancelled.
    func changes<Value: Sendable>(
        of query: Query,
        transform: @escaping @Sendable (QuerySnapshot) throws -> Value
    ) -> AsyncThrowingStream<Value, any Error> {
        let (stream, continuation) = AsyncThrowingStream<Value, any Error>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let handle = ListenerHandle()
        add(1)
        continuation.onTermination = { _ in
            handle.remove()
            self.add(-1)
        }
        handle.hold(
            // Metadata changes are included so that an empty list is reported once the server
            // confirms what was first only an empty cache.
            query.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    continuation.finish(throwing: FirestoreRepositorySupport.map(error))
                    return
                }
                // An empty answer from the cache only means that the server has not answered.
                guard let snapshot, !(snapshot.metadata.isFromCache && snapshot.isEmpty) else {
                    return
                }
                do {
                    continuation.yield(try transform(snapshot))
                } catch {
                    continuation.finish(throwing: FirestoreRepositorySupport.map(error))
                }
            }
        )
        return stream
    }

    private func add(_ delta: Int) {
        lock.withLock { running += delta }
    }
}

/// Removes a listener once, whether the iteration ends before or after it is registered.
private final class ListenerHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var registration: (any ListenerRegistration)?
    private var isRemoved = false

    func hold(_ registration: any ListenerRegistration) {
        lock.withLock {
            if isRemoved {
                registration.remove()
            } else {
                self.registration = registration
            }
        }
    }

    func remove() {
        lock.withLock {
            isRemoved = true
            registration?.remove()
            registration = nil
        }
    }
}

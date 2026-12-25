import Foundation

/// The open streams of an in-memory repository, grouped by what they observe.
struct ObserverRegistry<Key: Hashable & Sendable, Value: Sendable> {
    private var observers: [UUID: (key: Key, send: @Sendable (Value) -> Void)] = [:]

    var count: Int {
        observers.count
    }

    mutating func add(_ token: UUID, key: Key, send: @escaping @Sendable (Value) -> Void) {
        observers[token] = (key, send)
    }

    mutating func remove(_ token: UUID) {
        observers[token] = nil
    }

    func send(_ value: Value, to key: Key) {
        for observer in observers.values where observer.key == key {
            observer.send(value)
        }
    }
}

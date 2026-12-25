import DedicationsDomain
@preconcurrency import FirebaseFirestore
import Foundation

extension Firestore {
    /// Runs `body` in a transaction and returns its value, or throws the error it threw.
    ///
    /// `body` runs again when another write gets in first. It must therefore read everything it
    /// needs before it writes, and keep no state between runs.
    ///
    /// Firestore retries most such collisions itself, but not all: the security rules are checked
    /// against the stored data, so a commit built on values that have since changed can be
    /// refused as not permitted, which Firestore treats as final. Such a commit writes nothing,
    /// and is read and tried again here. A write that really is not permitted is refused each
    /// time.
    func performTransaction<Value: Sendable>(
        _ body: @escaping @Sendable (Transaction) throws -> Value
    ) async throws -> Value {
        var attempt = 1
        while true {
            do {
                return try await commitTransaction(body)
            } catch let error where attempt < 6 && Self.isRefusal(error) {
                // Spreads the writers apart, so that they do not collide again.
                try await Task.sleep(for: .milliseconds(Int.random(in: 20...80) * attempt))
                attempt += 1
            }
        }
    }

    private static func isRefusal(_ error: any Error) -> Bool {
        let error = error as NSError
        return error.domain == FirestoreErrorDomain
            && error.code == FirestoreErrorCode.Code.permissionDenied.rawValue
    }

    private func commitTransaction<Value: Sendable>(
        _ body: @escaping @Sendable (Transaction) throws -> Value
    ) async throws -> Value {
        let outcome = TransactionOutcome<Value>()
        do {
            _ = try await runTransaction { transaction, errorPointer in
                do {
                    outcome.store(.success(try body(transaction)))
                } catch {
                    outcome.store(.failure(error))
                    errorPointer?.pointee = error as NSError
                }
                return nil
            }
        } catch {
            // Report what `body` threw as it was, not as Firestore carried it.
            if case .failure(let failure) = outcome.value {
                throw failure
            }
            throw error
        }
        guard case .success(let value) = outcome.value else {
            throw RepositoryError.operationFailed(reason: "The transaction did not run.")
        }
        return value
    }
}

/// Carries the result of the last run of a transaction out of its closure.
private final class TransactionOutcome<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Result<Value, any Error>?

    var value: Result<Value, any Error>? {
        lock.withLock { stored }
    }

    func store(_ result: Result<Value, any Error>) {
        lock.withLock { stored = result }
    }
}

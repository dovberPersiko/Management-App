import DedicationsDomain
@preconcurrency import FirebaseFirestore
import Foundation

extension Firestore {
    /// Runs `body` in a transaction and returns its value, or throws the error it threw.
    ///
    /// Firestore runs `body` again when another write gets in first. It must therefore read
    /// everything it needs before it writes, and keep no state between runs.
    func performTransaction<Value: Sendable>(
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

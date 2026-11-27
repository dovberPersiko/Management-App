import DedicationsDomain
@preconcurrency import FirebaseFirestore
import Foundation

enum FirestoreRepositorySupport {
    static func perform<Value>(
        _ operation: () async throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()
        do {
            let value = try await operation()
            try Task.checkCancellation()
            return value
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw map(error)
        }
    }

    static func decode<Document: Decodable>(
        _ type: Document.Type,
        from snapshot: DocumentSnapshot
    ) throws -> Document {
        do {
            return try snapshot.data(as: type)
        } catch {
            throw RepositoryError.invalidData(
                reason: "Firestore document at \(snapshot.reference.path) is invalid."
            )
        }
    }

    static func map(_ error: Error) -> Error {
        if let repositoryError = error as? RepositoryError {
            return repositoryError
        }
        if error is CancellationError {
            return CancellationError()
        }
        if error is DecodingError || error is DomainValidationError
            || error is FirestoreSchemaError
        {
            return RepositoryError.invalidData(reason: "Stored Firestore data is invalid.")
        }
        if error is URLError {
            return RepositoryError.unavailable
        }

        let code = FirestoreErrorCode.Code(rawValue: (error as NSError).code)
        switch code {
        case .unauthenticated:
            return RepositoryError.unauthorized
        case .permissionDenied:
            return RepositoryError.forbidden
        case .unavailable, .deadlineExceeded, .resourceExhausted:
            return RepositoryError.unavailable
        case .cancelled:
            return CancellationError()
        case .alreadyExists, .aborted:
            return RepositoryError.operationFailed(
                reason: "The write conflicted with another update.")
        case .dataLoss, .invalidArgument:
            return RepositoryError.invalidData(reason: "Firestore rejected invalid data.")
        default:
            return RepositoryError.operationFailed(reason: "The Firestore operation failed.")
        }
    }

    static func creationTimestamp(from snapshot: DocumentSnapshot) throws -> Any {
        guard snapshot.exists else {
            return FieldValue.serverTimestamp()
        }
        guard let createdAt = snapshot.data()?["createdAt"] as? Timestamp else {
            throw RepositoryError.invalidData(
                reason:
                    "Firestore document at \(snapshot.reference.path) has no creation timestamp."
            )
        }
        return createdAt
    }
}

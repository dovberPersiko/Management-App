import DedicationsDomain
@preconcurrency import FirebaseFirestore
import Foundation
import Testing

@testable import DedicationsData

@Test
func firestoreErrorsMapToDomainRepositoryErrors() {
    let permissionError = NSError(
        domain: FirestoreErrorDomain,
        code: FirestoreErrorCode.permissionDenied.rawValue
    )
    let unavailableError = NSError(
        domain: FirestoreErrorDomain,
        code: FirestoreErrorCode.unavailable.rawValue
    )
    let unauthenticatedError = NSError(
        domain: FirestoreErrorDomain,
        code: FirestoreErrorCode.unauthenticated.rawValue
    )

    #expect(FirestoreRepositorySupport.map(permissionError) as? RepositoryError == .forbidden)
    #expect(FirestoreRepositorySupport.map(unavailableError) as? RepositoryError == .unavailable)
    #expect(
        FirestoreRepositorySupport.map(unauthenticatedError) as? RepositoryError
            == .unauthorized
    )
}

@Test
func cancelledRepositoryWorkPreservesCancellation() async {
    let task = Task {
        try await FirestoreRepositorySupport.perform {
            try await Task.sleep(for: .seconds(10))
        }
    }
    task.cancel()

    await #expect(throws: CancellationError.self) {
        try await task.value
    }
}

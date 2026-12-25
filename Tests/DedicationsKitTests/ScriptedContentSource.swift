import DedicationsDomain
import DedicationsKit

/// A source whose content and failures the test sets, and which counts the reads.
actor ScriptedContentSource: PublishedContentSource {
    private(set) var reads: [String: Int] = [:]
    private var currentApplication: PublishedApplication?
    private var currentCatalogRevision = "c1"
    private var currentTypes: [PublishedType] = []
    private var currentDedications: [PublishedDedication] = []
    private var failure: RepositoryError?
    private var isHeld = false
    private var held: [CheckedContinuation<Void, Never>] = []

    func set(application: PublishedApplication?) {
        currentApplication = application
    }

    func set(catalogRevision: String, types: [PublishedType]) {
        currentCatalogRevision = catalogRevision
        currentTypes = types
    }

    func set(dedications: [PublishedDedication]) {
        currentDedications = dedications
    }

    func fail(with error: RepositoryError?) {
        failure = error
    }

    /// Makes `application` wait for `release`.
    func hold() {
        isHeld = true
    }

    func release() {
        isHeld = false
        held.forEach { $0.resume() }
        held = []
    }

    func application(_ id: ApplicationID) async throws -> PublishedApplication? {
        try count("application")
        if isHeld {
            await withCheckedContinuation { held.append($0) }
        }
        return currentApplication
    }

    func catalogRevision() throws -> String {
        try count("catalogRevision")
        return currentCatalogRevision
    }

    func types() throws -> [PublishedType] {
        try count("types")
        return currentTypes
    }

    func dedications(of id: ApplicationID) throws -> [PublishedDedication] {
        try count("dedications")
        return currentDedications
    }

    private func count(_ name: String) throws {
        reads[name, default: 0] += 1
        if let failure {
            throw failure
        }
    }
}

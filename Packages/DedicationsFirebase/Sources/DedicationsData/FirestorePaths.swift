import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// The collections of the Firestore schema, described in `Docs/FIRESTORE_SCHEMA.md`.
extension Firestore {
    var applicationCollection: CollectionReference {
        collection("apps")
    }

    var dedicationTypeCollection: CollectionReference {
        collection("dedicationTypes")
    }

    var publishedTypeCollection: CollectionReference {
        collection("publishedDedicationTypes")
    }

    var publishedCatalogDocument: DocumentReference {
        collection("publishedCatalog").document("current")
    }

    func applicationDocument(_ id: ApplicationID) -> DocumentReference {
        applicationCollection.document(id.value)
    }

    /// Bundle identifiers are reserved in lower case, so letter case cannot tell two apart.
    func bundleReservation(_ bundleIdentifier: String) -> DocumentReference {
        collection("bundleIdentifiers").document(bundleIdentifier.lowercased())
    }

    func recordCollection(_ applicationId: ApplicationID) -> CollectionReference {
        applicationDocument(applicationId).collection("dedications")
    }

    func recordDocument(
        _ id: DedicationID,
        applicationId: ApplicationID
    ) -> DocumentReference {
        recordCollection(applicationId).document(id.value)
    }

    func dedicationTypeDocument(_ id: DedicationTypeID) -> DocumentReference {
        dedicationTypeCollection.document(id.value)
    }

    func publishedApplicationDocument(_ id: ApplicationID) -> DocumentReference {
        collection("publishedApps").document(id.value)
    }

    func publishedDedicationCollection(_ applicationId: ApplicationID) -> CollectionReference {
        publishedApplicationDocument(applicationId).collection("dedications")
    }
}

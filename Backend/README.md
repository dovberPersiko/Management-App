# DedicationsBackend

This directory is the version-controlled Firebase boundary. The current configuration is intentionally safe but unusable: Firestore denies every read and write.

Before implementation:

1. Create separate development and production Firebase projects.
2. Copy `.firebaserc.example` to `../.firebaserc` and set local aliases.
3. Define administrator authorization and consumer-read policy.
4. Add Firebase Emulator Suite tests for every rule path.
5. Deploy rules only after emulator tests pass.

Do not commit service-account keys, `GoogleService-Info.plist`, or production project IDs.

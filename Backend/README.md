# DedicationsBackend

Firebase configuration is rooted at [`../firebase.json`](../firebase.json). It configures the default Firestore database, checked-in rules and indexes, plus local Authentication and Firestore emulators.

The Firestore rules allow reads from the `published…` collections, require a valid active `admins/{uid}` record for administrative access, and deny client writes to administrator grants. Administrative writes use exact schemas and server timestamps. A change that affects the public side must write the matching public copy in the same transaction, and a counter moves only with the record that justifies it.

Use the local demo project, which has no live resources:

```sh
make firebase-emulators
```

The Emulator Suite UI runs at `http://127.0.0.1:4000`, Firestore at port `8080`, and Authentication at port `9099`.

`make firebase-dev` starts the emulators with the demo data loaded. With emulators already running, `make firebase-seed` reloads it. The seed command refuses any project but `demo-dedications-local`, and any remote host.

Run `make firebase-rules-install` once and `make firebase-rules-test` to exercise both Authentication and Firestore emulators. The suite covers public reads, denied writes, non-administrators, administrator grants, schema validation, counters, schedules, placements, atomic publication, logout, and revocation. The CLI is pinned as a local npm dependency; Node.js, npm, and Java are required, and no live project is contacted.

Run `make firebase-repositories-test` to exercise the Swift Firebase repositories against fresh Auth and Firestore emulator state. They run on an iOS Simulator inside a small host app, so they need macOS with Xcode. The test target resets only the demo project and is skipped during ordinary `make test` runs.

`admin/backup-firestore.mjs` backs up and restores the data ([Operations](../Docs/OPERATIONS.md#backup-and-restore)).

See [Firebase Environment Setup](../Docs/FIREBASE_SETUP.md) before creating projects, registering iOS apps, changing aliases, or running any deployment command. See [Administrator Authorization](../Docs/ADMIN_AUTHORIZATION.md) for grant and revocation procedures, and [Firestore Schema](../Docs/FIRESTORE_SCHEMA.md) for document contracts.

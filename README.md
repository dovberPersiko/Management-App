# Dedications Management System

Foundation for centrally managing text-only dedications across multiple published iOS apps. The repository contains validated domain models, administrator authentication, application management, server-enforced Firestore authorization, Firebase repository adapters, a native administration app, and a reusable Swift package. Dedication and type editing workflows remain placeholders.

## Components

- **DedicationsAdmin** — SwiftUI iOS app for administrators.
- **DedicationsBackend** — Firestore rules, indexes, and Firebase deployment configuration.
- **DedicationsKit** — package consumed by client apps to fetch and present dedications.
- **DedicationsDomain** — Firebase-independent business contracts and rules.
- **DedicationsData** — concrete persistence and service adapters.
- **DedicationsAdminPresentation** — explicit admin dependency composition.
- **DedicationsTestSupport** — in-memory actors implementing every repository contract.

See [Architecture](Docs/ARCHITECTURE.md) for dependency rules and trade-offs, and [the plan](PLAN.md) for tasks, acceptance criteria and status.

## Repository Layout

```text
Apps/DedicationsAdmin/    SwiftUI app and MVVM presentation
Sources/                  Domain, presentation, SDK, and test-support targets
Tests/                    Swift Testing targets for the root package
Packages/                 DedicationsFirebase: the Firebase data layer and its tests
Backend/                  Firestore rules, indexes, and Firebase guidance
Docs/                     Architecture decisions
```

## Requirements

- Xcode 26 or newer; CI uses the default Xcode of the GitHub `macos-26` runner
- Swift 6.2 or newer
- XcodeGen 2.45 or newer only when regenerating the checked-in project
- Node.js, npm, and Java only when validating backend configuration locally

The admin app targets iOS 26. Package modules currently target iOS 17 so they can integrate with older published apps; this compatibility floor must be confirmed before public API work starts.

## Getting Started

```sh
make build
make test
make admin-build
```

Run `make check` before opening a pull request. Open `DedicationsManagement.xcodeproj` to run the admin shell. If `project.yml` changes, run `make project` and commit the regenerated project.

Run `make firebase-emulators` for local Authentication and Firestore, then `make firebase-seed` in another terminal for example data. This uses the non-live `demo-dedications-local` project ID. See [Firebase Environment Setup](Docs/FIREBASE_SETUP.md) and [Firestore Schema](Docs/FIRESTORE_SCHEMA.md) before connecting any real project.

Run `make firebase-rules-install` once to install the pinned local Firebase CLI and test SDK, then `make firebase-rules-test` to verify login identity, administrator grants, public reads, denied writes, schema validation, application ownership, atomic publication, logout, and revocation.

Run `make firebase-repositories-test` to start isolated emulators and execute Firebase repository integration tests. They need macOS with Xcode, because they run on an iOS Simulator. These cover administrator authentication, application/type/dedication CRUD, server timestamps, public projection rebuilds, authorization failures, conflicts, and cancellation.

The administration app includes authenticated and unauthenticated roots, application search, creation, editing, activation, details, denormalized dedication counts, placeholder dedication and type editors, settings, reusable state views, and English/Hebrew localization. Debug builds use Firebase emulators by default; set `DEDICATIONS_USE_CONFIGURED_FIREBASE=1` only when intentionally testing a staging project.

## Configuration

Firebase is isolated to `DedicationsData`; Domain and Presentation remain vendor-independent. Keep `GoogleService-Info.plist`, service-account keys, and CLI tokens out of version control. Copy `.firebaserc.example` to `.firebaserc` locally and replace the staging and production placeholders. Follow [Administrator Authorization](Docs/ADMIN_AUTHORIZATION.md) to grant or revoke access without exposing privileged credentials.

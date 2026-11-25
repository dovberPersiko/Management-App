# Dedications Management System

Foundation for centrally managing text-only dedications across multiple published iOS apps. The repository will contain a native administration app, Firebase infrastructure, and a reusable Swift package. Task 01 intentionally provides architecture and buildable shells only; no dedication, authentication, or Firestore behavior is implemented.

## Components

- **DedicationsAdmin** — SwiftUI iOS app for administrators.
- **DedicationsBackend** — Firestore rules, indexes, and Firebase deployment configuration.
- **DedicationsKit** — package consumed by client apps to fetch and present dedications.
- **DedicationsDomain** — Firebase-independent business contracts and rules.
- **DedicationsData** — concrete persistence and service adapters.

See [Architecture](Docs/ARCHITECTURE.md) for dependency rules and trade-offs, and [Roadmap](Docs/ROADMAP.md) for the planned delivery sequence.

## Requirements

- Xcode 27 or newer
- Swift 6.2 or newer
- XcodeGen 2.45 or newer only when regenerating the checked-in project
- Firebase CLI only when validating or deploying backend configuration

The admin app targets iOS 26. Package modules currently target iOS 17 so they can integrate with older published apps; this compatibility floor must be confirmed before public API work starts.

## Getting Started

```sh
make build
make test
make admin-build
```

Run `make check` before opening a pull request. Open `DedicationsManagement.xcodeproj` to run the admin shell. If `project.yml` changes, run `make project` and commit the regenerated project.

## Configuration

Firebase is deliberately not linked yet. When a Firebase project is selected, keep `GoogleService-Info.plist`, service-account keys, and production identifiers out of version control. Copy `Backend/.firebaserc.example` to `.firebaserc` locally and replace the placeholder. The initial Firestore rules deny every request until an authenticated access model and emulator tests are implemented.

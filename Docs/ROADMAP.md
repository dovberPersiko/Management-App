# Development Roadmap

## Phase 1 — Foundation (complete)

- Establish package and admin app boundaries.
- Document dependency direction, security posture, and trade-offs.
- Add build, format, and smoke-test commands.
- Add deny-all Firebase configuration placeholders.

## Phase 2 — Domain Design (in progress)

- Resolve the open product and security questions in this document.
- Define application, dedication, localization, schedule, placement, and ordering models. **Complete.**
- Add model validation, serialization, and unit tests. **Complete.**
- Define repository protocols, dependency containers, and offline mocks. **Complete.**
- Define use-case contracts.
- Add use cases and exhaustive tests for runtime activation, ordering, and localization fallback.

## Phase 3 — Firebase Data Layer

- Configure Firebase CLI, deny-all rules, indexes, and local Auth/Firestore emulators. **Complete.**
- Define administrative/public schemas, serialization DTOs, initial types, indexes, and emulator seed data. **Complete.**
- Manually create and select separate Firebase projects for development and production.
- Add Firebase Apple SDK products only to Data and composition targets.
- Define Firestore paths, DTOs, mappers, indexes, and error translation.
- Add Firebase email/password adapter and strict-concurrency error translation. **Complete.**
- Implement application, dedication, dedication-type, and published-content Firebase repositories. **Complete.**
- Add emulator integration tests for repository CRUD, projections, failures, and cancellation. **Implemented; run `make firebase-repositories-test`.**
- Test Authentication and Firestore rules with the Firebase Emulator Suite. **Implemented: 16 emulator tests; run `make firebase-rules-test` after rule changes.**

## Phase 4 — Administration App

- Implement sign-in, restored-session, authorization, error, and logout states. **Complete.**
- Build the localized SwiftUI shell, composition root, tab structure, typed navigation, reusable state views, previews, Dynamic Type behavior, and right-to-left support. **Complete.**
- Add application management workflows using MVVM. **Complete.**
- Add dedication management workflows using MVVM.
- Connect dedication types and editing placeholders to repository-backed view models.
- Add validation and complete accessibility states for editing workflows.
- Add unit tests and focused UI tests for critical flows.

## Phase 5 — DedicationsKit

- Freeze a minimal public configuration and rendering API.
- Implement async loading, live updates, caching, and deterministic ordering.
- Provide splash-screen and dedicated-screen SwiftUI integration examples.
- Validate compatibility in at least two consumer applications.

## Phase 6 — Operations and Release

- Add CI for formatting, tests, simulator builds, and Firebase rule tests.
- Define staging, production promotion, rollback, monitoring, and audit procedures.
- Version and document `DedicationsKit` using semantic versioning.

## Decisions Required Before Phase 2

1. Minimum iOS version of every consumer application.
2. Whether consumer reads are public, App Check-protected, or authenticated.
3. Administrator roles, invitation flow, and audit requirements.
4. Required locale fallback behavior and whether locale codes are BCP 47 tags.
5. Schedule timezone semantics and expected behavior when the device is offline.
6. Whether app identifiers are bundle identifiers or backend-issued immutable IDs.

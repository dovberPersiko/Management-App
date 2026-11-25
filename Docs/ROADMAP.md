# Development Roadmap

## Phase 1 — Foundation (complete)

- Establish package and admin app boundaries.
- Document dependency direction, security posture, and trade-offs.
- Add build, format, and smoke-test commands.
- Add deny-all Firebase configuration placeholders.

## Phase 2 — Domain Design

- Resolve the open product and security questions in this document.
- Define application, dedication, localization, schedule, placement, and ordering models.
- Define repository protocols and domain validation.
- Add exhaustive unit tests for activation, scheduling, ordering, and localization fallback.

## Phase 3 — Firebase Data Layer

- Select Firebase projects for development and production.
- Add Firebase Apple SDK products only to Data and composition targets.
- Define Firestore paths, DTOs, mappers, indexes, and error translation.
- Test Authentication and Firestore rules with the Firebase Emulator Suite.

## Phase 4 — Administration App

- Implement sign-in and authorization states.
- Add application and dedication management workflows using MVVM.
- Add validation, loading, empty, error, and accessibility states.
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

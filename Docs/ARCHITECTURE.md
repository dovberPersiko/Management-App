# Architecture

## Scope

This document defines the system boundaries. The Firestore schema and administrator authorization policy are established; public SDK behavior and dedication presentation remain future work.

## System Context

```text
Administrator -> DedicationsAdmin -> Firebase Authentication
                              \----> Cloud Firestore

Consumer iOS app -> DedicationsKit -> Cloud Firestore
```

Each consumer app is identified independently. Firestore will be the remote source of truth; exact document paths and authorization claims remain deliberately undecided until access requirements are confirmed.

## Module Boundaries

| Module | Responsibility | Allowed dependencies |
| --- | --- | --- |
| `DedicationsDomain` | Entities, value objects, use cases, repository protocols | Swift standard library/Foundation only |
| `DedicationsData` | Firebase adapters, DTOs, mapping, repository implementations | Domain and Firebase SDKs |
| `DedicationsKit` | Stable consumer facade and reusable SwiftUI presentation | Domain only |
| `DedicationsAdminPresentation` | Admin dependency container and presentation contracts | Domain only |
| `DedicationsAdmin` | Native app, admin workflows, and final dependency composition | Presentation, Domain, and Data |
| `DedicationsTestSupport` | In-memory actors for tests and previews | Domain only |
| `Backend` | Firestore rules, indexes, emulator/deployment configuration | Firebase tooling |

Dependencies point inward: Presentation and Data depend on Domain; Domain never imports Firebase or SwiftUI. `DedicationsKit` depends on contracts rather than Data, so a consumer can supply any backend implementation. Protocols belong to the layer that consumes the capability, normally Domain. Concrete implementations are assembled at app or SDK composition roots.

## Architectural Decisions and Trade-offs

### One repository, multiple build products

A local Swift package holds reusable modules while a native Xcode target hosts the admin app. This makes boundaries compiler-enforced and lets consumer apps depend only on `DedicationsKit`. The cost is coordinating package and app build settings in one repository.

The admin app links Domain, Data, and AdminPresentation products. Its composition root configures Firebase and injects `FirebaseAuthenticationRepository` into `AuthenticationViewModel`; no view constructs a repository.

### MVVM with explicit dependency injection

SwiftUI views own `@MainActor`, `@Observable` view models. Dependencies enter through protocols and initializers, with no service locator or DI framework. This is easy to test and trace, but composition roots become more verbose as the system grows.

`AdminDependencies` groups administrative repositories for presentation. `DedicationsKitDependencies` groups the public repository and cache. Both store `Sendable` protocol existentials and are created explicitly by their composition roots.

### Firebase isolated in Data

Firestore snapshots, timestamps, authentication objects, and errors must be mapped before crossing into Domain. This prevents vendor lock-in from contaminating business rules and tests. It adds mapping code, which is intentional rather than accidental duplication.

### Structured concurrency

Repository APIs will be `async throws`; live updates will use `AsyncSequence` where appropriate. Mutable shared state must be actor-isolated. Cancellation should flow from SwiftUI tasks to Firebase listeners. This avoids parallel callback APIs but requires careful listener cleanup.

### Administrative and public repositories

`ApplicationsRepository`, `DedicationsRepository`, and `DedicationTypesRepository` expose administrative reads and writes. Dedication identity operations require both application and dedication IDs because Firestore document IDs are only unique within an application's subcollection. `AuthenticationRepository` owns session operations. `PublishedDedicationsRepository` returns the dedicated `PublishedDedication` projection and has no write methods; it never fabricates administrative timestamps or activation state absent from public documents. `DedicationsCache` stores the same public projection locally, but it cannot modify the remote published source.

All repository protocols are `Sendable`, use `async throws`, and expose only domain models and domain errors. Actor-backed implementations in `DedicationsTestSupport` prove that Firebase is replaceable and keep unit tests offline.

### Conservative consumer compatibility

The new admin app targets iOS 26. Package modules temporarily target iOS 17 because they must enter already-published apps. Supporting older systems limits use of the newest APIs; the deployment floor must be confirmed before freezing `DedicationsKit`'s public surface.

## Data and Security Direction

Admin writes require Firebase Authentication and an active `admins/{uid}` record checked by Firestore rules. Authentication and authorization are deliberately separate: a valid Firebase user without the grant cannot read private data. Clients cannot write administrator records, preventing self-promotion. Public reads are restricted to `publishedApps`; App Check remains a future hardening decision. Secrets and production identifiers stay outside Git.

Firebase persists the authenticated user. On launch, the repository waits for Auth initialization, reloads the user, forces an ID-token refresh, and verifies the administrator document from the Firestore server. This adds a network dependency to session restoration, but avoids treating stale local identity state as authorization. Rules still enforce every data request if the UI or repository is bypassed.

Local development uses Authentication and Firestore emulators with the non-live `demo-dedications-local` project ID. Development and production are separate Firebase projects selected through explicit CLI aliases. Configuration is checked in, but environment plists, CLI authentication, and service-account material are not. No production deployment is part of the repository setup task.

Firestore stores private administration data under `apps`, `dedicationTypes`, and `admins`. Consumer-visible projections live under `publishedApps`, carry a schema version, and omit operational metadata. A public app parent document is the visibility gate for its dedication subcollection. Administrative mutations and public projections are written atomically; bulk rebuilds stage children while the parent is absent, then publish by creating the parent. See `Docs/FIRESTORE_SCHEMA.md` for the complete contract.

Multilingual content, schedule evaluation, ordering, activation, and placement are domain concerns. Firebase documents should be treated as transport records rather than domain models. Time-based decisions should use an injected clock and UTC instants so they are deterministic in tests.

## Domain Validation

Domain models use throwing initializers, and decoding calls the same initializers so persisted data cannot bypass invariants. Identifiers are typed stable ASCII keys and use the same 128-character path contract as Firestore. Language identifiers are normalized and validated as canonical BCP 47 tags, with the same five-language and 35-character limits enforced by the backend. Bundle identifiers use reverse-DNS syntax; sort orders are nonnegative; audit timestamps are chronological; translations and placements are nonempty; and a bounded schedule requires its end to be later than its start.

Required translations depend on an application's supported languages, so they cannot be validated by `Dedication` construction alone. `Application.validate(dedication:)` checks ownership and requires a translation for every supported language. Extra translations are allowed to support staged localization changes.

# Architecture

## Scope

This document defines boundaries for the foundation. It does not finalize the Firestore schema, public SDK API, authentication policy, or dedication behavior.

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
| `DedicationsKit` | Stable consumer facade and reusable SwiftUI presentation | Domain and Data |
| `DedicationsAdmin` | Admin workflows, MVVM presentation, dependency composition | Domain and Data |
| `Backend` | Firestore rules, indexes, emulator/deployment configuration | Firebase tooling |

Dependencies point inward: Presentation and Data depend on Domain; Domain never imports Firebase or SwiftUI. Protocols belong to the layer that consumes the capability, normally Domain. Concrete implementations are assembled at app or SDK composition roots.

## Architectural Decisions and Trade-offs

### One repository, multiple build products

A local Swift package holds reusable modules while a native Xcode target hosts the admin app. This makes boundaries compiler-enforced and lets consumer apps depend only on `DedicationsKit`. The cost is coordinating package and app build settings in one repository.

### MVVM with explicit dependency injection

SwiftUI views own `@MainActor`, `@Observable` view models. Dependencies enter through protocols and initializers, with no service locator or DI framework. This is easy to test and trace, but composition roots become more verbose as the system grows.

### Firebase isolated in Data

Firestore snapshots, timestamps, authentication objects, and errors must be mapped before crossing into Domain. This prevents vendor lock-in from contaminating business rules and tests. It adds mapping code, which is intentional rather than accidental duplication.

### Structured concurrency

Repository APIs will be `async throws`; live updates will use `AsyncSequence` where appropriate. Mutable shared state must be actor-isolated. Cancellation should flow from SwiftUI tasks to Firebase listeners. This avoids parallel callback APIs but requires careful listener cleanup.

### Conservative consumer compatibility

The new admin app targets iOS 26. Package modules temporarily target iOS 17 because they must enter already-published apps. Supporting older systems limits use of the newest APIs; the deployment floor must be confirmed before freezing `DedicationsKit`'s public surface.

## Data and Security Direction

Admin writes require Firebase Authentication and server-enforced authorization, not UI checks. Consumer read access, App Check, custom claims, and environment separation are unresolved. Firestore rules remain deny-all until those decisions and emulator tests exist. Secrets and production identifiers stay outside Git.

Multilingual content, schedule evaluation, ordering, activation, and placement are domain concerns. Firebase documents should be treated as transport records rather than domain models. Time-based decisions should use an injected clock and UTC instants so they are deterministic in tests.

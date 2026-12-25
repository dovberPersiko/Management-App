# Architecture

## Scope

This document defines the layers, the dependencies each may have, and the decisions behind them. Tasks and their status are in [PLAN.md](../PLAN.md); document paths are in [FIRESTORE_SCHEMA.md](FIRESTORE_SCHEMA.md). Sections marked **Planned** describe a decision that a later task implements.

## System Context

```text
Administrator -> DedicationsAdmin --Firebase SDK--> Authentication, Cloud Firestore
                                                         |
Consumer iOS app -> DedicationsKit --HTTPS (planned)-----+  public content only
```

Cloud Firestore is the remote source of truth. Consumer apps are identified independently and can read only the public projections.

## Layers and Modules

| Layer | Module or folder | Responsibility | May import |
| --- | --- | --- | --- |
| Domain | `Sources/DedicationsDomain` | Entities, value objects, validation, repository contracts, errors | Foundation |
| Data | `Packages/DedicationsFirebase/Sources/DedicationsData` | Firebase adapters, document mapping, error mapping | Foundation, Domain, FirebaseAuth, FirebaseCore, FirebaseFirestore |
| Presentation (logic) | `Sources/DedicationsAdminPresentation` | View models and the admin dependency container | Foundation, Observation, Domain |
| Presentation (views) | `Apps/DedicationsAdmin/Sources/Presentation`, `PreviewSupport` | SwiftUI screens, navigation and previews | Foundation, SwiftUI, CoreGraphics, AdminPresentation, Domain |
| Composition | `Apps/DedicationsAdmin/Sources/Application` | Builds concrete dependencies, localizes error messages | Foundation, SwiftUI, AdminPresentation, Data, Domain |
| Consumer SDK | `Sources/DedicationsKit` | Public facade, and later caching, rules and reusable views | Foundation, SwiftUI, Domain |
| Test support | `Sources/DedicationsTestSupport` | In-memory repositories and cache | Foundation, Domain |
| Repository contracts | `Sources/DedicationsRepositoryContracts` | The behavior every repository must have. Used by test targets only | Foundation, Testing, Domain |
| Infrastructure | `Backend/`, `Scripts/`, `.github/`, `Config/` | Security rules, indexes, emulators, build and CI scripts | Not imported by Swift code |

Dependencies point inward. Domain imports no Firebase and no UI framework. Views never import Data, so a screen cannot reach Firebase directly.

The repository holds two Swift packages. The root package has no external dependencies, because Swift Package Manager downloads every dependency a package declares, even for products an app does not use. Firebase belongs to `Packages/DedicationsFirebase`, which only the admin app and its tests use.

`make boundaries` (`Scripts/check-module-boundaries.sh`) enforces the "May import" column and the empty dependency list of the root package, and runs in CI. A new source folder fails the check until it has a rule. When a rule changes, change the script and this table together.

## Repository Pattern

Repository protocols live in Domain, are `Sendable`, use `async throws`, and expose only domain models and domain errors.

- `ApplicationsRepository`, `DedicationsRepository`, `DedicationTypesRepository`: administrative reads and writes. A dedication is identified by application ID and dedication ID together, because document IDs are unique only within an application.
- `AuthenticationRepository`: sign-in, session restoration and sign-out.
- `PublishedDedicationsRepository`: read-only `PublishedDedication` projections. It never invents administrative timestamps or activation state that public documents do not hold.
- `DedicationsCache`: local copy of the public projection. It cannot change the remote source.

`DedicationRecordsRepository` is the V2 contract for dedications. It replaces `DedicationsRepository` when the Firebase adapter is rewritten in TASK-09.
- Callers ask for a change (publish, archive, restore and so on) instead of writing a record. The implementation applies the `DedicationRecord` method to the stored record in one atomic step.
- A write carries a `DedicationRecordReference` with the revision the caller read. An older revision is refused as a conflict. Reordering does not advance the revision.
- `move` places a record after another one. `DisplayOrder` calculates the positions for every implementation.
- `copy` keeps only the languages the target application supports and always creates a draft.
- `recordChanges` emits the current list and then each new one.

`ApplicationsObserving`, `DedicationTypesObserving` and `AuthenticationStateObserving` extend the older contracts with live updates. The Firebase authentication adapter adopted its contract in TASK-07, and the others follow in TASK-09.

While a session is open, the authentication adapter listens to the administrator's own `admins/{uid}` document. The rules stop allowing that read as soon as the grant is removed, and the adapter then signs out. A disabled account keeps its token for up to an hour, so revoking access always goes through the grant.

Each contract in `DedicationsRepositoryContracts` is an enum of scenarios that takes a repository factory. The in-memory implementations run them now, and the Firebase ones must run the same scenarios.

Firebase implementations are in Data. Actor-backed implementations in Test Support keep unit tests offline and show that Firebase is replaceable.

## Dependency Injection

Dependencies are passed through initializers. There is no service locator and no DI framework.

`AdminCompositionRoot` configures Firebase once, creates the concrete repositories, and hands them to `AdminDependencies`. `DedicationsKitDependencies` does the same for a consumer app with a public repository and a cache. Views and view models never construct a repository. The cost is that composition roots grow with the system.

## Navigation

`AdminRootView` switches between restoring, signed out and signed in. The signed-in shell is a `TabView` with one `NavigationStack` per tab that needs it. Destinations are typed `AdminRoute` values resolved with `navigationDestination(for:)`. Creation and editing use sheets.

## Error Handling

| Where | Error | Rule |
| --- | --- | --- |
| Domain | `DomainValidationError` | Models validate in their throwing initializers, and decoding goes through the same initializers. |
| Repositories | `RepositoryError`, `AuthenticationError` | Data maps every Firebase error to one of these before it leaves the module. |
| Any async work | `CancellationError` | Repositories pass it through unchanged instead of reporting a failure. |
| View models | user-facing `String` | An injected `errorMessageProvider` turns errors into localized text, so view models stay free of string catalogs. |

Screens show loading, empty and error states from shared views, and an error state offers retry where repeating the action is safe. One exception to localized text exists today: `operationFailed(reason:)` shows its reason, a fixed English sentence written in the Data module.

**Planned:** TASK-10 replaces that reason with a localized message. Only the applications list treats `CancellationError` separately from a failure today; the other view models follow in TASK-10. DedicationsKit keeps showing cached content when a refresh fails (TASK-18).

## Concurrency

- Swift 6 with complete strict concurrency checking.
- View models are `@MainActor` and `@Observable`. Views start async work with `.task` or `Task`.
- Domain values are immutable `Sendable` types.
- Repository methods check for cancellation before and after backend calls. Current reads are one-shot server reads.
- Shared mutable state outside the main actor belongs in an actor. No Grand Central Dispatch.
- The Firebase repositories are `@unchecked Sendable`: they hold only immutable references to Firebase objects and rely on the thread safety of the SDK. The compiler does not check this, so do not add mutable state to them.

**Planned:** live updates are exposed as `AsyncSequence` values that remove their listener when iteration ends (TASK-09).

## Decisions

Dov approved D1 to D6 on 25 December 2026.

| # | Decision | Trade-off |
| --- | --- | --- |
| D1 | Continue the existing repository instead of starting over. | Keeps working code, and also inherits schema V1 gaps that TASK-06, 08 and 13.1 must close. |
| D2 | DedicationsKit reads Firestore through its public REST API, with no Firebase dependency. | Consumer apps stay free of the SDK and Kit logic is testable on Linux. Content refreshes on launch, on foreground and at an interval instead of by live push. |
| D3 | Future-dated dedications may be downloaded and are hidden until their start. | They appear on time offline. Someone inspecting network traffic can see them early. |
| D4 | Only an application's default language is required to publish. | Nobody is pushed to invent translations. Some readers see default-language text. |
| D5 | iOS builds and tests run on GitHub Actions macOS runners, other tests on Linux. | No Mac is needed. macOS jobs are slower, and billed if the repository is private. |
| D6 | No Android client now. | Less work. The data format stays platform-neutral for a later reader. |
| D7 | One repository holds the admin app target, a root Swift package and a separate Firebase package. | The compiler enforces module boundaries and consumer apps download no Firebase. There are two manifests to maintain. |
| D8 | MVVM with initializer injection. | Easy to test and trace, more wiring code. |
| D9 | Firebase types stay inside Data. | Domain is backend-independent, at the cost of mapping code. |
| D10 | Package modules support iOS 17 while the admin app targets iOS 26. | The Kit fits older published apps but cannot use the newest APIs. The floor is confirmed before the Kit's API is frozen (TASK-17). |
| D11 | Session restoration reloads the user, refreshes the token and reads the administrator record from the server. | Stale local identity is never treated as authorization. Restoring a session needs the network. |
| D12 | A change to a type's titles hides affected applications, rebuilds their public content and restores them. | Public content is never mixed, but can be unavailable if the rebuild is interrupted. **Planned** replacement: a public type catalog (TASK-06 and 09). |

## Data and Security

Administrative writes require Firebase Authentication and an active `admins/{uid}` record, checked by Security Rules. Clients cannot write administrator records. Public reads are limited to `publishedApps`, whose documents omit operational metadata. A public application document is the visibility gate for its dedications: private and public changes are written atomically, and bulk rebuilds stage children while the parent is absent. App Check is evaluated in TASK-25. Secrets and production identifiers stay outside Git.

Local development and automated tests use emulators with the non-live `demo-dedications-local` project. Staging and production are separate Firebase projects. See [FIREBASE_SETUP.md](FIREBASE_SETUP.md). Nothing is deployed to production without explicit approval.

Schedules, ordering, placement and language fallback are domain concerns. Stored instants are UTC. **Planned:** time-based display logic takes an injected clock (TASK-19 and 21); today view models read `Date.now`.

## Domain Validation

Identifiers are typed ASCII keys with the same 128-character path contract as Firestore. Language identifiers are canonical BCP 47 tags, with the backend's limits of five languages and 35 characters. Text limits mirror Firestore, counting UTF-16 units as Security Rules do, so vowel points count toward the limit: 200 units for application names and dedication titles and names, 100 for localized type titles, 2,000 for descriptions and 255 for bundle identifiers. Bundle identifiers use reverse-DNS syntax, sort orders are nonnegative, audit timestamps are chronological, translations and placements are nonempty, and a bounded schedule ends after it starts.

Publishing requires text in the application's default language only (D4). `missingLanguages(in:)` lists the supported languages without text. The V2 rules require the same. **Planned:** the V1 rules that are still loaded require every supported language until TASK-09.

### Models

| Specification name | Type |
| --- | --- |
| Application, DedicationType, DedicationPlacement | Same names |
| Dedication | `DedicationRecord` (draft, published version, status, order, soft deletion) holding `DedicationContent` versions |
| LocalizedContent | `DedicationTranslation` |
| SupportedLanguage | `LanguageIdentifier` |
| PublicationStatus, PublicationSchedule, Administrator | Same names |
| Presentation settings | `PresentationSettings`, attached to `Application` when it is stored (TASK-13) |

`Dedication` is the schema V1 shape that the current data layer still uses. It is removed when the data layer moves to schema V2 (TASK-09).

A record changes only through its methods. The stored statuses are draft, published, unpublished and archived; a schedule, start inclusive and end exclusive, decides whether published content is upcoming, current or expired. A soft-deleted record cannot change until it is restored, and a restored published record comes back unpublished.

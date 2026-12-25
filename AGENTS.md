# Repository Guidelines

## Project Structure

- `Apps/DedicationsAdmin/`: native SwiftUI administration app. Keep app startup in `Application/` and feature UI in `Presentation/`.
- `Sources/DedicationsDomain/`: entities, value objects, use cases, and repository protocols. This target must not import Firebase, SwiftUI, or concrete persistence code.
- `Packages/DedicationsFirebase/`: a separate package with `DedicationsData` (repository implementations, Firebase adapters, DTOs and mapping) and its tests. It may depend on `DedicationsDomain`. The root package must keep no external dependencies.
- `Sources/DedicationsKit/`: public consumer SDK facade and reusable SwiftUI presentation. Keep its public API small and source-compatible.
- `Sources/DedicationsAdminPresentation/`: dependency containers and presentation-layer contracts for the admin app.
- `Sources/DedicationsTestSupport/`: actor-backed repository and cache implementations for tests and previews.
- `Backend/`: Firebase rules, indexes, and deployment documentation. Never place credentials here.
- `Tests/`: Swift Testing targets mirroring package modules.
- `Docs/`: architecture decisions.
- `PLAN.md`: tasks, dependencies, acceptance criteria and status. Update it with every task.

## Build and Verification

Use the checked-in Xcode project for normal work:

- `make build`: compile all Swift package modules.
- `make test`: run package tests.
- `make admin-build`: build the admin app for a generic iOS Simulator (`CONFIGURATION=Release` for production settings).
- `make admin-ui-test`: run the UI tests on a Simulator and keep their screenshots.
- `make scripts-test`: test the build and boundary check scripts.
- `make boundaries`: check that each module imports only what `Docs/ARCHITECTURE.md` allows.
- `make lint`: check Swift formatting without modifying files.
- `make format`: apply the repository's `swift-format` rules.
- `make check`: run the boundary check, lint, package tests, and the admin build.
- `make project`: regenerate the Xcode project with XcodeGen after changing `project.yml`.
- `make firebase-emulators`: start local Auth and Firestore against the safe demo project.
- `make firebase-seed`: clear and load deterministic demo Firestore documents.
- `make firebase-validate`: verify that the Firebase CLI can load Firestore rules and indexes.
- `make firebase-rules-test`: run Firestore authorization and schema tests against emulators.
- `make firebase-measure-schema`: measure the Schema V2 prototype against the Security Rules limits.
- `make firebase-repositories-test`: run Swift Firebase repository integration tests against fresh emulators.

## Architecture and Coding Conventions

Use Swift 6 language mode, four-space indentation, and one primary type per file. Prefer structs and immutable state. Types use `PascalCase`; properties, functions, and enum cases use `camelCase`. Use `async`/`await`; do not introduce completion-handler wrappers or GCD when a concurrency API exists.

Presentation follows MVVM. View models are `@MainActor` and use Observation. Inject dependencies through protocols and explicit initializers; do not add a dependency-injection framework. Keep Firebase types behind the Data layer. Do not expose Firebase models from Domain or `DedicationsKit`.

Use native SwiftUI controls, semantic text styles, and leading/trailing alignment. Add user-facing text to `Apps/DedicationsAdmin/Resources/Localizable.xcstrings` in English and Hebrew. New feature views need previews covering representative data plus relevant dark-mode, right-to-left, or accessibility Dynamic Type states. Reuse the shared loading, empty, and error components instead of creating feature-specific variants.

Administrative repositories may read and write. `PublishedDedicationsRepository` is consumer-facing and must remain read-only. Repository protocols and backend-independent errors belong in Domain; concrete persistence belongs in Data. Keep mocks in `DedicationsTestSupport`.

## Testing and Changes

Use Swift Testing (`@Test`, `#expect`). Name tests after observable behavior, for example `expiredDedicationIsNotActive()`. Add unit tests for domain rules and data mapping; use emulator-backed integration tests only for Firebase boundaries.

Commit subjects should be short and imperative, such as `Add Firestore repository adapter`. Pull requests must state scope, architectural impact, verification performed, and unresolved risks. Include screenshots for visible UI changes. Never commit `GoogleService-Info.plist`, service-account keys, or production Firebase identifiers.

Never deploy Firebase configuration, enable billing, or enable paid services without explicit approval. Use the `demo-dedications-local` project for emulator work and explicit `--project staging` or `--project production` flags for future live commands.

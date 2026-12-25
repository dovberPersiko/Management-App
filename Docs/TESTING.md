# Testing

What proves each item of the testing list (TASK-24), how to run it, and what only a person can
check.

## Running

| Command | What runs | Needs |
| --- | --- | --- |
| `swift test` | Unit tests of the root package | Swift |
| `make test` | The same, and those of the Firebase package | macOS, Xcode |
| `make scripts-test` | Build, boundary and seed scripts | Node.js |
| `make firebase-rules-test` | Security rules and administration scripts, on the emulators | Node.js, Java |
| `make kit-integration-test` | DedicationsKit against the seeded emulator | Node.js, Java, Swift |
| `make firebase-repositories-test` | Firebase repositories, and administrator to client, on the emulators | macOS, Xcode |
| `make admin-ui-test`, `make samples` | Admin app and sample app UI tests, with screenshots | macOS, Xcode |

CI runs all of them on every pull request. None can reach a live project.

The demo data holds two applications: **Demo Prayers** (English and Hebrew) and **Hebrew
Community** (Hebrew only).

## Unit tests

| Item | Where |
| --- | --- |
| Domain validation | `DomainModelsTests`, `ValidationBoundaryTests` |
| Language fallback | `LanguageFallbackTests`, `DedicationsEngineTests` |
| Scheduling logic | `PublicationModelTests`, `DedicationsEngineTests`, `DedicationTimingTests` |
| Ordering | `DisplayOrderTests` |
| Status transitions | `PublicationModelTests` |
| Repository interactions | `InMemoryContractTests`, `RepositoryContractsTests` |
| Error handling | `FirestoreRepositorySupportTests`, the view model tests |
| View model behavior | `DedicationsAdminPresentationTests` |
| Cache invalidation | `DedicationsClientTests` |

## Integration tests

In `FirebaseRepositoriesIntegrationTests` unless noted.

| Item | Where |
| --- | --- |
| Firebase Authentication | `authenticationMeetsContract`, `returningAdministratorIsStillSignedIn`, `disabledAccountIsRefused` |
| Firestore operations | The `…MeetContract` tests |
| Transactions and protected counters | `simultaneousChangesKeepTheCountersCorrect`, `changingTheTypeOfADedicationMovesItsReference` |
| Public copy synchronization | `repositoriesMaintainThePublicProjection` |
| Administrator permissions | `removingTheGrantEndsAnOpenSession`, `repositoriesMapAuthorizationAndConflictFailures` |
| Concurrent modifications | `simultaneousMixedChangesEndConsistent`, `twoAdministratorsCannotTakeTheSameIdentifier` |
| Application and type deletion | `anApplicationWithARemovedDedicationCannotBeDeleted`, `repositoriesMaintainThePublicProjection` |
| DedicationsKit | `whatTheAdministratorPublishesReachesTheClientApps`, `FirestoreRESTIntegrationTests` |

## Security rules tests

In `Backend/rules-tests`.

| Item | Where in `rules.test.mjs` or `validation.test.mjs` |
| --- | --- |
| Anonymous users, non-administrators, revoked administrators | The same three tests run for each: public reads only, no private reads, no writes |
| Authorized administrators | "an administrator", and the validation tests |
| Revocation while connected | "an administrator's access" |
| Invalid data | `validation.test.mjs` |
| Counter manipulation | "gaps of V1" |
| Unpublished content | "publication" |

## UI tests

In `Apps/DedicationsAdmin/UITests`, on sample data, without a backend.

| Item | Where |
| --- | --- |
| Authentication | `SignInUITests` |
| Application management | `ApplicationEditorUITests`, `ApplicationDeletionUITests` |
| Dedication editing and publishing | `DedicationEditorUITests`, `DedicationsListUITests` |
| Dedication type management | `DedicationTypesUITests` |
| Preview | `DedicationEditorUITests` |
| Right to left | `SectionScreenshotTests`, `AccessibilityUITests` |
| Dark Mode and Dynamic Type | `AccessibilityUITests`, `LaunchScreenshotTests`, `KitSampleUITests` |
| VoiceOver | `AccessibilityUITests` and `SignInUITests` check that controls are described. Hearing it is manual |
| Offline and error recovery | `SectionScreenshotTests`, `SignInUITests`, `ApplicationEditorUITests` |

## Manual checks on a real iPhone, against staging

Not done yet. It needs the staging project ([setup](FIREBASE_SETUP.md)) and a signed `Staging`
build with the final bundle identifier. Record the date, the
commit, the device and the iOS version with the result.

**Administrator app**

- [ ] Sign in. Close and reopen the app: still signed in.
- [ ] Create an application with Hebrew and English, and one with Hebrew only.
- [ ] Add the default types.
- [ ] In each application, save a draft, preview it, publish it.
- [ ] Edit a published dedication: the client app keeps the old text until you publish.
- [ ] Reorder, unpublish, delete and restore.
- [ ] Airplane mode: saving fails with a message, and succeeds after reconnecting.
- [ ] Revoke your own grant with `manage-admins.mjs`: the app returns to the sign-in screen.
      Grant it again with `--allow-used-account`.

**Client app** (the [guide](KIT.md#adding-it-to-an-app))

- [ ] Each application shows its own dedications and nothing of the other.
- [ ] A change appears on returning to the app once the refresh interval (15 minutes) has passed,
      or after a relaunch.
- [ ] Airplane mode after one load: the content stays, also after relaunching.
- [ ] A start and an end a few minutes away happen on time with the screen open.

**Accessibility**, in both apps

- [ ] With VoiceOver, write and publish a dedication, and read the list in the client app.
- [ ] Hebrew: the layout runs right to left, and names read correctly.
- [ ] Dark Mode and the largest text size: nothing is cut off or unreadable.

# Dedications Management System: master plan

Prepared 25 December 2026. **Status: approved by Dov on 25 December 2026, including decisions D1 to D6. TASK-01 is in progress.**

This plan covers all 25 tasks plus TASK-13.1. It continues the existing `Management-App` repository, runs entirely in the cloud, and assigns the coding to Sonnet 5.6. This file is updated with every task.

## 1. Approved decisions

| # | Decision | Recommended | Why, and what the alternative costs |
|---|---|---|---|
| D1 | Start fresh or continue `Management-App`? | Continue it | Much of Phases 1 and 2, and the start of Phase 3, already exist there, and the module boundaries match your specification. Starting over would repeat that work. |
| D2 | How do client apps read Firestore? | DedicationsKit uses Firestore's public REST API and has no Firebase dependency | None of the four other app repositories I checked uses Firebase today. This keeps the SDK and its gRPC dependencies out of them, and lets the Kit's logic be tested on Linux. The cost is refresh on launch, on foreground and at an interval instead of live push. A Firebase SDK adapter can be added later behind the same protocol. |
| D3 | May a future-dated dedication be downloaded before its start date? | Yes, and the Kit hides it until the start time | It then appears on time even when the phone is offline. The cost is that someone who inspects network traffic could see the name early. The alternative keeps it private, but it appears only after an online refresh. |
| D4 | Which languages must be filled in before publishing? | Only the app's default language | Missing languages show the default-language text, and the editor warns you. The current code requires every language, which would push administrators to invent translations, against your rule. |
| D5 | Where do iOS builds run? | GitHub Actions macOS runners, with most tests on cheaper Linux runners | See section 4. |
| D6 | Is Android in scope? | Not now | Your specification is iOS only, but some of your apps also have Android versions. The database format stays platform-neutral, so an Android reader can be added later without a schema change. |

## 2. What already exists

I read `Management-App` at commit `e487924` (28 November 2026). It has one branch, no open pull requests, and no automated builds.

**Working foundation**
- Swift 6 package with separate Domain, Data, Kit, Admin Presentation and Test Support modules, plus an iOS 26 admin app.
- Validated domain models, repository protocols and in-memory implementations.
- Firebase sign-in with a server-side administrator record that clients cannot change.
- Security rules, seed data and Firebase emulators.
- Application list, creation, editing and activation, in Hebrew and English.

**Placeholder or missing**
- The dedication editor and dedication types screens are placeholders. There is no dedications list or dashboard.
- DedicationsKit contains one dependency container. It has no fetching, cache, engine or UI.
- There is no staging environment, CI, UI test target, soft deletion, draft workflow or global dedications.

**What I verified today**
- All 16 existing security rules tests pass in the cloud container.
- The Swift tests (64 test functions) were **not** run, because Swift is not installed in this container. Their status is unknown until TASK-01 sets up cloud builds.

### Integrity gaps confirmed in the emulator

I ran these as a signed-in administrator, or as an anonymous reader where stated. The current rules allow all of them.

| Gap | Severity | Fixed in |
|---|---|---|
| Set a dedication counter to 9999 without changing any dedication | High | TASK-08, 13.1 |
| Create a dedication without updating the counters | High | TASK-08, 13.1 |
| Delete an application that still has dedications, leaving orphans | High | TASK-08, 13.1 |
| Delete a dedication type that is still in use | High | TASK-08, 13.1 |
| Change the default language while dedications exist | High | TASK-08, 13 |
| Create two applications with the same bundle identifier | Medium | TASK-08, 12 |
| Anonymous reader lists every published application | Medium | TASK-08 |

From reading the code, two more:
- **Counter race (high).** Saving a dedication reads the old record, then writes in a separate batch. Two devices saving at once can leave a wrong count. Fixed in TASK-09 by using transactions.
- **Renaming a type hides apps (high).** Each public dedication stores a copy of the type's name. A rename removes every affected app's public content, rewrites it, then restores it. If the phone loses connection midway, those apps stay empty. Fixed in TASK-06 and 09 with one public type catalog.

## 3. Main design changes (Schema V2)

No live Firebase project is connected in the repository, so V2 can replace V1 without a data migration. Please tell me if you have a live project with real data.

### Collections

| Path | Access | Contents |
|---|---|---|
| `admins/{uid}` | Own record only, no client writes | Administrator grant |
| `apps/{appId}` | Administrators | Settings and protected `dedicationCount` |
| `apps/{appId}/dedications/{id}` | Administrators | Draft, last published version, status, schedule, order, `deletedAt` |
| `dedicationTypes/{typeId}` | Administrators | Names, order, status and protected `referenceCount` |
| `bundleIdentifiers/{bundleId}` | Administrators | Reservation that makes bundle identifiers unique |
| `sharedDedications/{id}` | Administrators | Content shown in several apps (built in TASK-23) |
| `publishedApps/{appId}` | Public, by exact ID only | Languages, presentation settings and a revision number |
| `publishedApps/{appId}/dedications/{id}` | Public | Only the fields a client app needs |
| `publishedDedicationTypes/{typeId}` | Public | Type names and order |
| `publishedSharedDedications/{id}` | Public | Shared content and its audience (built in TASK-23) |
| `publishedCatalog/current` | Public | Revision number for types and shared content |

### Rules of behavior

1. **Drafts.** Each private dedication holds a working draft and the last published version. Saving a draft leaves the public copy alone. Publishing copies the draft into the published version and the public record in one transaction.
2. **Status.** Stored values are draft, published, unpublished and archived. "Scheduled" and "expired" are calculated from the dates, so nothing has to run on a timer.
3. **Dates.** Stored in UTC. The start is inclusive and the end is exclusive. The editor picks dates in a time zone it shows on screen, defaulting to the administrator's own.
4. **Order.** Position values are spaced 1,024 apart, with document ID as the tie-breaker. Moving an item normally changes one record.
5. **Counters.** `dedicationCount` includes soft-deleted records, so an application cannot be permanently deleted while anything remains. Rules accept a counter change only with the matching dedication change in the same transaction.
6. **Missing text.** Requested language, then its base language (`en-US` to `en`), then the app default. If none has text, the dedication is hidden. If its type is missing, the dedication shows without a type label.
7. **Fewer reads.** The Kit first reads two small revision records, and downloads dedications only when a revision changed.
8. **Names.** No code path translates or transliterates. Copying to another app carries over only text that exists in a language the target supports, and saves the copy as a draft.
9. **Shared dedications.** One public copy with an audience of "all" or a list of app IDs. An app's own override of placement or order wins over the shared value.

## 4. Working in the cloud without your Mac

| Work | Where it runs |
|---|---|
| Writing code, security rules tests, emulator tests | Cloud container (rules tests already proven today) |
| Domain, engine, cache and Kit networking tests | Linux runner on GitHub Actions, in an official Swift image |
| Admin app build, Firebase Swift tests, SwiftUI and UI tests | macOS runner on GitHub Actions, in the iOS Simulator |
| Checking screens | UI tests capture Hebrew, English, dark mode and large-text screenshots, which I review and attach |
| Testing on your iPhone | TestFlight build uploaded from the macOS runner |
| Staging and production deployment | Manually started GitHub Actions job. Production also needs your approval each time. |

**Cost.** `Management-App` is public for now, and [standard GitHub runners are free for public repositories](https://docs.github.com/en/actions/reference/runners/github-hosted-runners). If it becomes private again, macOS runners are [billed by the minute](https://docs.github.com/en/billing/reference/actions-runner-pricing), so Linux tests run on every push and macOS only when a pull request is ready.

**What the cloud cannot do.** The Simulator does not replace a real iPhone or a hands-on VoiceOver check. Those need about one TestFlight session from you, in TASK-24.

## 5. How the work will run

- **Models.** Opus 5.6 wrote this plan and reviews each task. Sonnet 5.6 writes the code.
- **Order.** One task at a time in the order below, each in its own branch and pull request.
- **Definition of done.** Acceptance criteria checked with evidence in the pull request, relevant tests passing, documentation updated, and a code review completed with no open critical or high-severity finding.
- **Review.** A separate review pass with Opus 5.6 after each task. You merge each pull request unless you tell me otherwise.
- **Checkpoints.** I stop for your review at the end of each phase.
- **Safety.** Tests use only the `demo-dedications-local` emulator project and refuse to start against any other. No credentials go in the repository. Nothing reaches production without your explicit approval.

### What I need from you, and when

| Before | You provide |
|---|---|
| TASK-01 | Approval of this plan, and `download.swift.org` allowed in the cloud environment (optional: gives faster checks before GitHub runs) |
| End of TASK-05 | A staging Firebase project with email sign-in on, and your choice of database region, which is hard to change later |
| TASK-24 | An Apple App Store Connect API key stored as a GitHub secret, the admin app's bundle identifier, and one TestFlight session |
| TASK-25 | A production Firebase project, a billing decision, and deployment approval |

## 6. Execution order

TASK-01 → 02 → 03 → 04 → 05 → 06 → 07 → 08 → 09 → 10 → 11 → 12 → 13 → 13.1 → 16B → 14 → 15 → 16A → 22 → 17 → 18 → 19 → 21 → 20 → 23 → 24 → 25

Four changes from your numbering:
- **16B before 14 and 15.** The list filters by type, and the editor needs types to choose from.
- **22 directly after the editor.** The draft and publish format is fixed in TASK-06, so finishing the workflow early avoids rebuilding the editor.
- **21 before 20.** The display components need final scheduling behavior.
- **23 is designed in TASK-06** and built later, so it needs no second schema change.

## 7. Tasks

Status values: **Not started**, **Partial** (code exists but criteria are unmet or unverified), **In progress**, **Done**. A Done task has its criteria verified. Its pull request may still be waiting for a merge.

### Phase 1: Foundation

#### TASK-01 Project setup
- **Status:** In progress: one criterion is still open. **Depends on:** plan approval.
- **Exists:** repository structure, Makefile, emulator configuration, Git configuration.
- **Work:** commit `PLAN.md`; add Linux and macOS CI; rename "development" to "staging" and complete the local, staging and production separation; add a UI test target; replace the roadmap with this plan.
- **Accepted when:**
  - [x] A pull request runs formatting, Swift tests, rules tests and an admin app build without your Mac. (PR #1, commit `2dc6dd4`)
  - [ ] All existing tests pass, or each failure is recorded and fixed. (one intermittent failure is recorded and not yet fixed)
  - [x] I can read build logs and Simulator screenshots from the cloud container. (logs download directly; each new screenshot storage host has to be allowed first)
  - [x] Each environment has its own configuration, and a Debug build cannot select production. (`Staging` builds in CI since commit `a5b16e5`; the build script test covers production selection)
  - [x] A secret scan finds no credentials in the repository. (gitleaks 8.30.1, full history, 25 December 2026)
- **Evidence (25 December 2026, GitHub Actions, commit `2dc6dd4`):** secret scan, security rules and build script tests, Swift tests on Linux, formatting, 67 Swift package tests, 3 Firebase repository tests on a Simulator, the Release build and 3 UI tests all passed.
- **Fixed during this task:** the admin app had no launch screen, so it ran in a 320x480 window. `XCUIDevice.appearance` had no effect under `xcodebuild`, so UI tests now set the appearance through a Debug-only launch argument.
- **Open:** `repositoriesMapAuthorizationAndConflictFailures` failed once (commit `e590cac`): one of its three administrator writes was refused as `forbidden`. It passed on the next run. Each write now has its own expectation so a repeat identifies it. The cause is not known.
- **Seen again (25 December 2026):** on commit `a5b16e5` the integration test's emulator request got a non-success response. A temporary job that repeated the three tests failed in 3 of the first 14 runs: twice with a refused administrator write right after a user change, once on the emulator request. This points to the test setup, which is not yet proven.
- **Cause found (25 December 2026):** after a refused write the document existed and the same save succeeded three seconds later. The likely cause is a write sent again when Firestore restarted its streams after sign-in. Making sign-in wait for that notification (PR #5) did not stop it: 3 of 26 repeated runs still failed at the first write after sign-in. TASK-09 replaces these writes with transactions and repeats the tests.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Two medium findings, both fixed: the unedited placeholder in `.firebaserc` let a staging file that named the production project through, and CI never built the `Staging` configuration. Accepted low findings: actions are pinned to version tags rather than commit hashes, and the dark mode UI test forces the appearance instead of using the system setting.

#### TASK-02 Architecture design
- **Status:** Done (PR #2). **Depends on:** 01. Started while TASK-01 had open criteria, as Dov allowed for long-running checks.
- **Exists:** architecture document and compiler-enforced module boundaries.
- **Work:** record decisions D1 to D6, error handling, concurrency, navigation and the Kit's transport.
- **Accepted when:**
  - [x] Every layer in your specification has a documented responsibility and list of allowed dependencies.
  - [x] An automated check fails if Domain or DedicationsKit imports Firebase.
  - [x] Each major decision is recorded with its trade-off.

#### TASK-03 Domain models
- **Status:** Done (PR #3). **Depends on:** 02.
- **Exists:** Application, Dedication, DedicationType, translations, placement and validation.
- **Work:** add publication status, schedule, draft and published versions, soft deletion, administrator, and presentation settings; apply decision D4.
- **Accepted when:**
  - [x] Every model in your list exists and compiles without Firebase or UI imports.
  - [x] Tests cover valid, invalid and boundary values for every rule.
  - [x] Allowed and forbidden status transitions are tested.
  - [x] A dedication with only default-language text is valid, and its missing languages are reported.
- **Evidence (25 December 2026, cloud container):** 75 Swift tests pass on Linux with Swift 6.2.3. Line coverage of `DedicationsDomain` misses 24 lines. The macOS build and tests passed on commit `6abc9e4`.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. One medium finding, fixed: text limits counted characters, while Security Rules count UTF-16 units, so pointed Hebrew text could pass the app and be refused by the backend.

#### TASK-04 Repository contracts
- **Status:** Done (PR #4). **Depends on:** 03.
- **Exists:** repository protocols, live-update protocols, in-memory versions and a shared scenario suite.
- **Work:** add publish, unpublish, archive, restore, reorder, copy, permanent deletion, change observation and authentication state.
- **Accepted when:**
  - [x] No contract exposes a Firebase type.
  - [x] One shared test suite defines the expected behavior, and the in-memory versions pass it.
  - [x] The public repository has no write methods.
- **Evidence (25 December 2026, cloud container):** 87 Swift tests pass on Linux, including every scenario in `DedicationsRepositoryContracts`. The module boundary check allows `DedicationsDomain` to import only Foundation. `PublishedDedicationsRepository` declares one read method.
- **Left for later tasks:** the Firebase adapters adopt the new contracts and run the same scenarios (TASK-07 and 09). Refusing to delete an application that still has dedications is TASK-12.
- **Review (Opus 5.6, 25 December 2026):** no critical findings. Two high findings, both fixed: one scenario compared audit dates that a server replaces, and the records scenarios used a dedication type that a backend was not told to create. Medium findings on untested rules and on public order after a move are fixed.

### Phase 2: Firebase

#### TASK-05 Firebase setup
- **Status:** In progress: the staging deployment waits for the staging project. **Depends on:** 04.
- **Exists:** emulators, indexes, demo data for two applications, a one-command start, guards against other projects and a manual staging deployment workflow. Firebase SDK is pinned to 13.3.0.
- **Work:** move to Firebase 13 ([13.3.0 was the latest in the release notes I read](https://firebase.google.com/support/release-notes/ios), and it needs Xcode 26.2 or newer); add the staging deployment job using short-lived credentials instead of a key file; seed Demo Prayers (Hebrew and English) and Hebrew Community (Hebrew only).
- **Accepted when:**
  - [x] Emulators start and seed with one command. (`make firebase-dev`, run in the cloud container)
  - [x] Tests and the seed script refuse any project that is not the demo project, and a test proves it.
  - [ ] Rules and indexes deploy to staging from CI, once you have created the project. (steps in `Docs/FIREBASE_SETUP.md`)
  - [ ] The production job cannot run without a separate approval.

#### TASK-06 Database schema
- **Status:** Done (PR #7): design in [Docs/FIRESTORE_SCHEMA.md](Docs/FIRESTORE_SCHEMA.md). **Depends on:** 05.
- **Work:** specify every V2 field, limit, index and transaction, including shared dedications. First measure a prototype against Firestore's limits: [10 or 20 record lookups and 1,000 expressions per request](https://firebase.google.com/docs/firestore/quotas).
- **Accepted when:**
  - [x] Every requirement in your schema list maps to a documented field or collection.
  - [x] Public records contain no private fields, and dedications reference types only by `typeId`.
  - [x] The largest planned transaction is shown to fit the limits, with the measurements recorded.
  - [x] The maximum number of languages per app is confirmed (five today).
- **Carried to TASK-08:** check the tightest transaction and a renumbering batch on the staging project, because the emulator may count limits differently.
- **For TASK-23:** public shared dedications expose the application IDs in their audiences. Confirm this before building.
- **Review (Opus 5.6, 25 December 2026):** three important findings, all fixed: shared dedications were not specified, removing a language with text was allowed against TASK-13, and renumbering touched the whole list against TASK-13.1. Also fixed: redundant document reads in the prototype, an overstated claim about the expression limit, and how client transactions work without queries.

#### TASK-07 Authentication
- **Status:** Done (PR #8). **Depends on:** 06.
- **Exists:** login, logout, session restoration and the administrator check.
- **Work:** observe sign-in state and administrator revocation while the app is open; add a script to grant and revoke administrators.
- **Accepted when:**
  - [x] Emulator tests cover login, logout, restoration, disabled accounts and non-administrators.
  - [x] Revoking an administrator blocks the next request and returns an open app to the login screen.
  - [x] No client can create or change an administrator record. (rules tests)
- **Review (Opus 5.6, 25 December 2026):** three important findings, all fixed: a preview repository no longer compiled, a new integration test would not compile, and `grant` would have trusted an account a stranger registered first. Also fixed: a failed sign-in over an open session, and the administrator list stopping at 100.

#### TASK-08 Security rules
- **Status:** In progress: waits for the staging project. **Depends on:** 06, 07.
- **Work:** implement V2 rules and close every gap in section 2.
- **Accepted when:**
  - [x] Each gap in section 2 has a test that is denied.
  - [x] Every collection is tested as anonymous, non-administrator, administrator and revoked administrator.
  - [x] Draft, archived and deleted content cannot be read publicly.
  - [ ] The rules also pass on staging, where limits are enforced for real.
- **Active:** TASK-09 moved the data layer and these rules became `Backend/firestore.rules`.
- **Review (Opus 5.6, 25 December 2026):** no way around authorization or the counters was found. Many validation checks had no test that failed without them. Table-driven tests were added, and removing the conditions one at a time was used to find the gaps. Counter values must now be integers and an archive date must be the server's time.

#### TASK-09 Firebase data layer
- **Status:** Done (PR #10). **Depends on:** 08, whose staging check is still open.
- **Work:** move every multi-record change into a transaction; add listeners; remove the type-rename rebuild.
- **Accepted when:**
  - [x] The Firebase versions pass the shared contract suite from TASK-04.
  - [x] Two simultaneous saves always leave correct counters.
  - [x] Renaming a type never hides published content.
  - [x] Cancelling a task stops its listener.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Three medium findings, all fixed: a move did not check that the records it goes between were still in place, a new draft in an unsupported language was refused as unauthorized, and renumbering, type changes and bundle identifier changes had no Firebase test.

### Phase 3: Admin app

#### TASK-10 App shell and navigation
- **Status:** Done (PR #11), verified by the iOS run of PR #13, which contains it. **Depends on:** 09.
- **Exists:** tabs for Applications, Types and Settings, plus loading, empty and error views.
- **Work:** add Dashboard and Dedications, and offline and retry states.
- **Accepted when:**
  - [x] All five sections open on iPhone in Hebrew and English.
  - [x] Each shared state has a preview and is shown by at least one real screen.
  - [x] Losing the connection shows the offline state, and retry recovers.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Two small ones fixed: pull to refresh on the dashboard did not wait for the load, and screenshot names used translated titles.

#### TASK-11 Login screen
- **Status:** Done (PR #12), verified by the iOS run of PR #13, which contains it. **Depends on:** 07, 10.
- **Work:** verify the existing screen, handle revocation, and add UI tests.
- **Added:** an offline state with a retry when a signed-in administrator opens the app without a connection. Before, the sign-in screen appeared.
- **Accepted when:**
  - [x] UI tests cover success, wrong password, invalid input, unauthorized account and logout.
  - [x] A returning administrator is not asked to sign in again.
  - [x] VoiceOver labels exist for every control and error.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Three medium ones fixed: the VoiceOver check could run before the error appeared, restoring a session was not tested against Firebase, and VoiceOver did not read a new error out.

#### TASK-12 Applications management
- **Status:** Done (PR #13). **Depends on:** 10, 11.
- **Work:** add guarded deletion, unique bundle identifiers and dedication counts.
- **Accepted when:**
  - [x] Two administrators cannot create the same application ID or bundle identifier.
  - [x] An application with any dedication, including a soft-deleted one, cannot be deleted, and the screen explains why.
  - [x] Deactivating an app hides its public content immediately on the server.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. One medium fixed: the delete UI test did not scroll to the button. Low, open: of two creates that collide, the loser may be told it lacks permission instead of that the identifier is taken.

#### TASK-13 Application settings
- **Status:** Done (PR #14), verified by the iOS run of PR #18, which contains it. **Depends on:** 12.
- **Work:** add presentation settings and safe language changes.
- **Accepted when:**
  - [x] The app and the rules both block a default-language change while dedications exist.
  - [x] Removing a language that has content is blocked with a clear explanation.
  - [x] Published settings reach the public record in the same transaction.
- **Review (Opus 5.6, 25 December 2026):** no critical, high or medium findings. Low, fixed: the message did not say that removed dedications count. Low, open for TASK-14: the app's sample mode for UI tests has no sample dedication records yet.

#### TASK-13.1 Data integrity hardening
- **Status:** Done (PR #15), verified by the iOS run of PR #18, which contains it. **Depends on:** 08, 09, 12, 13.
- **Work:** finish and stress-test counters, soft deletion, guarded permanent deletion, reordering and copying.
- **Accepted when:**
  - [x] Concurrency tests for create, delete, retype and reorder end with exact counters and matching public records.
  - [x] Permanent deletion works only on a soft-deleted record.
  - [x] When no space is left between two items, rebalancing touches a bounded number of records and keeps the order.
  - [x] An interrupted operation leaves either the old state or the new state, never a mixture.
  - [x] A copied dedication contains no text absent from its source.
- **Note:** rebalancing moves at most eight records, the moved one included. Only when no eight neighbors have room, which takes a long run of positions with no gap, is the whole list renumbered in its current order before the move.
- **Found by the tests:** when two writes update the same counters at the same moment, the rules can refuse the slower one as not permitted before Firestore sees the collision, and Firestore does not retry a refusal. The app now reads and tries again, up to six times. Reproduced in the emulator with the web client: without it four of five simultaneous writes were refused, with it none.
- **Open:** twice, a write made right after signing in reported a conflict or a refusal although nothing else had written. Seen in the emulator tests only. The likely cause is that Firestore sends it again after the sign-in reaches it. The tests now keep Firestore's log, so that the next time shows what happened.
- **Review (Opus 5.6, 25 December 2026):** no critical, high or medium findings. The later retry of refused transactions was reviewed too, with none either.

### Phase 4: Dedication management

#### TASK-16B Dedication types
- **Status:** Done (PR #16), verified by the iOS run of PR #18, which contains it. **Depends on:** 13.1.
- **Work:** build type management. Seed In memory of, For recovery, For success and For blessings, and keep the existing "In merit of" (לזכות) as a fifth type.
- **Accepted when:**
  - [x] A new type can be created and used without an app update.
  - [x] A type with references can be archived but not permanently deleted.
  - [x] Reference counts and order stay correct when two devices edit.
- **Note:** the five default types are offered in the app ("Add default types"), not written by a script, so each environment gets them without a deployment. Saving a type never changes its position; only moving does. Deactivating and archiving are one action: it keeps the public label and records when it happened. The list shows how many dedications use each type.
- **Review (Opus 5.6, 25 December 2026):** no critical findings. Fixed one high (renaming a type that another device had just archived restored it) and four medium: a save could undo a reorder made elsewhere; "Add default types" could replace a default that another device had renamed; a move was not checked against its unchanged neighbors; a failed action on an empty list was not shown.

#### TASK-14 Dedications list
- **Status:** Done (PR #17), verified by the iOS run of PR #18, which contains it. **Depends on:** 16B.
- **Work:** search, filters, ordering, duplication, deletion, and copying between apps.
- **Accepted when:**
  - [x] Search and filters work together, tested with 500 dedications.
  - [x] Reordering persists and matches the order client apps receive.
  - [x] Copying lists the languages that will be missing before it saves.
  - [x] Deletion asks for confirmation and can be undone from the trash.
- **Note:** the list can be reordered only while nothing is filtered out, since a position between two shown records says nothing about the hidden ones. Duplicating is a copy into the same application. A copy is always a draft.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Fixed three medium: a copy that succeeded was reported as failed when the reload after it failed, which invited a second copy; an application whose dedications could not be read blocked choosing another; dedication counts in the applications list stayed old until a manual refresh.

#### TASK-15 Dedication editor
- **Status:** Done (PR #18). **Depends on:** 14.
- **Work:** build the full editor, with a language tab per supported language.
- **Accepted when:**
  - [x] Every item in your editor list works for new and existing dedications.
  - [x] Publishing is blocked without default-language text, and other missing languages show a warning.
  - [x] Leaving with unsaved changes asks for confirmation.
  - [x] If another device changed the record, the save is refused and explained instead of overwriting it.
- **Note:** ordering is set by dragging in the list, not in the editor. An empty title is stored as the type's own title in that language; names are never filled in. The editor also publishes, unpublishes, archives and returns to draft, which TASK-22 builds on.
- **Review (Opus 5.6, 25 December 2026):** no critical findings. Fixed one high (choosing a type that had been archived meanwhile left the editor asking to reload a record that did not exist) and three medium: a title taken from one type stayed after choosing another; the message for a record changed elsewhere did not say that reloading replaces the typed text; types that failed to load could not be retried.

#### TASK-16A Dedication preview
- **Status:** Done (PR #19). PR #23 adds the test that changes every option. **Depends on:** 15.
- **Work:** preview language, direction, placement, appearance, text size and fallback. In TASK-20 it switches to the real Kit components.
- **Accepted when:**
  - [x] Each option in your list can be changed in the preview.
  - [x] Missing translations look the same as they will in a client app.
  - [x] Unsaved changes can be previewed without publishing them.
- **Note:** the preview draws its own plain card until TASK-20. The fallback rule (requested language, its base language, the app default) is in the domain, so the Kit will use the same code. Direction follows the language of the text shown unless the preview overrides it. The type label is in the same language as the text, and is left out when it repeats the heading: TASK-19 and TASK-20 must do the same.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Fixed two medium (no way to change the direction; a type label could be in another language than the text, or repeat the heading) and one low (the preview started light on a dark device).

#### TASK-22 Draft and publish workflow
- **Status:** Done, built across TASK-08, 09, 14 and 15 and verified by the iOS run of PR #19. **Depends on:** 15, 16A.
- **Accepted when:**
  - [x] Editing a published dedication leaves the public version unchanged until you publish again.
  - [x] Publish, unpublish and archive each update private and public records together.
  - [x] The app shows when a published dedication has unpublished changes.
  - [x] Drafts cannot be read publicly.
- **Evidence:** rules tests refuse public reads of private records, a public copy that differs from the published version, and a withdrawal that leaves the public copy; the repository contract covers unpublished changes, and the list marks them.

### Phase 5: DedicationsKit

#### TASK-17 Swift package setup
- **Status:** Done (PR #20, with the sample apps in PR #23). **Depends on:** 22.
- **Work:** define the public API and configuration; support iOS 17 and newer, which matches the lowest version I found in your apps; add semantic versioning.
- **Accepted when:**
  - [x] A sample SwiftUI app and a sample UIKit app integrate it using only the public API.
  - [x] Adding the Kit does not add Firebase to a client app. If it does, the Kit moves to its own repository.
  - [x] CI detects breaking changes to the public API.
- **Note:** the public API and use are in [Docs/KIT.md](Docs/KIT.md). The root package has no dependencies, so the Kit adds no Firebase. The API check compares each pull request with its base branch.
#### TASK-18 Fetching and caching
- **Status:** Done (PR #20), verified by the iOS run of PR #23, which contains it. **Depends on:** 17.
- **Accepted when:**
  - [x] Cached content appears at launch with no connection.
  - [x] A failed or invalid refresh never removes valid content.
  - [x] An unchanged revision downloads no dedications.
  - [x] Simultaneous refresh calls make one network request.
  - [x] Deactivating an app or unpublishing a dedication clears it from the cache after the next successful refresh.
- **Evidence:** `DedicationsClientTests` and `FirestoreRESTSourceTests`; `make kit-integration-test` reads the seeded emulator under the real rules without signing in.
- **Review (Opus 5.6, 25 December 2026), with TASK-17:** no critical findings. Fixed one high (one dedication in a newer format stopped all updates in released apps) and two medium (any "not found" answer cleared the cache, not only Firestore's; an updated app kept a cache without the dedications its older Kit had left out).
- **Open:** that the live service, like the emulator, answers requests without signing in is checked on the staging project.
#### TASK-19 Dedications engine
- **Status:** Done (PR #21), verified by the iOS run of PR #23, which contains it. **Depends on:** 18.
- **Accepted when:**
  - [x] Every rule in section 3 has tests that use an injected clock.
  - [x] The same input always gives the same output order.
  - [x] Unknown schema versions, missing types and missing translations behave as documented and never crash.
  - [x] It runs without Firebase or UI imports.
- **Evidence:** `DedicationsEngineTests`, `LanguageFallbackTests` and `FirestoreRESTSourceTests`. The clock is a parameter. The admin preview decides text and labels with the same `DedicationText`. The rules for shared dedications (rule 9) are tested in TASK-23, which builds them.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Fixed two medium: a type label could still be in another language than the text; only the first of the device's languages was considered.

#### TASK-21 Scheduled publishing
- **Status:** Done (PR #22), verified by the iOS run of PR #23, which contains it. **Depends on:** 19.
- **Accepted when:**
  - [x] Tests cover the exact start, the exact end and one millisecond on either side.
  - [x] Tests cover both daylight-saving changes in Israel and New York.
  - [x] An open app updates at the next start or end time without a refresh.
  - [x] The editor always shows which time zone its dates use.
- **Evidence:** `DedicationsEngineTests` (boundaries, the four 2026 changes, and a followed selection on a manual clock) and `DedicationTimingTests`. The editor shows a time zone, which can be changed, and the list says when a published dedication starts or ended.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Fixed two medium: a suggested start kept the current seconds, which the picker does not show; the test of an open screen did not prove that the dedication appears at its start.

#### TASK-20 SwiftUI components
- **Status:** In progress: the screenshots wait to be looked over (PR #23). **Depends on:** 19, 21.
- **Work:** build the four components with replaceable styles, plus a UIKit wrapper.
- **Accepted when:**
  - [x] Two visibly different styles work without changing Kit code.
  - [ ] Screenshots cover Hebrew, English, dark mode and the largest text size without clipping.
  - [x] VoiceOver reads each dedication as one clear sentence.
  - [x] An app can use the data API without the components.
- **Note:** `Examples/KitSample` also serves the first criterion of TASK-17. The administrator preview draws with `DedicationRow`.
- **Review (Opus 5.6, 25 December 2026):** no critical or high findings. Fixed one medium: a screen left open refreshed only on returning to the foreground, although decision D2 promises an interval.

### Phase 6: Several applications

#### TASK-23 Global dedications
- **Status:** Not started. **Depends on:** 20, 22.
- **Work:** implement the shared records designed in TASK-06.
- **Accepted when:**
  - [ ] One edit updates a shared dedication in every selected app.
  - [ ] Each app can override placement and order, and conflicts follow the documented rule.
  - [ ] An app never displays a dedication that was not assigned to it.
  - [ ] An app that lacks the dedication's language follows the normal fallback.

### Phase 7: Quality and production

#### TASK-24 Testing and integration
- **Status:** Partial. **Depends on:** 23.
- **Work:** fill gaps in the four test groups you listed. Tests are written during each task, not saved for this one.
- **Accepted when:**
  - [ ] Every item in your unit, integration, rules and UI lists maps to a passing test or a recorded manual check.
  - [ ] Both demonstration apps show the correct content from admin edit to client display.
  - [ ] You have run the checklist on a real iPhone against staging, including VoiceOver.
- **Done so far:** [Testing](Docs/TESTING.md) maps every item of your lists to its tests and holds the checklist for the iPhone. New UI tests cover correcting a refused application, renaming one, the accessibility audit of the main screens, and writing in Hebrew at the largest text size in Dark Mode. A new integration test publishes from the administrator's repositories to both demonstration applications and reads the result through DedicationsKit.
- **Still open:** tests for the shared dedications of TASK-23, and the run on an iPhone.
- **Review (Opus 5.6, 25 December 2026):** no significant findings. Two inexact lines in the testing guide were corrected.

#### TASK-25 Deployment and documentation
- **Status:** Partial. The guides are written; the rehearsals need staging. **Depends on:** 24.
- **Work:** deployment, backup, migration, rollback, monitoring and integration guides; evaluate MFA, roles, invitations and audit trails.
- **Accepted when:**
  - [ ] A full deployment and rollback have been rehearsed on staging.
  - [ ] A backup has been restored and checked. [Scheduled backups require the paid Blaze plan](https://firebase.google.com/docs/firestore/backups), so I will ask before using them.
  - [ ] A new app can be integrated by following the guide alone.
  - [ ] You have received a recommendation on each additional security feature.
  - [ ] Production is deployed only after your explicit approval.
- **Done so far:** [Operations](Docs/OPERATIONS.md) covers deployment, backup, rollback, schema changes, monitoring, releases and the security features. [KIT.md](Docs/KIT.md) has the steps for a new app. `Backend/admin/backup-firestore.mjs` backs up and restores on the free plan, and a test compares the data before and after in the emulator. It has not run against a live project.
- **Review (Opus 5.6, 25 December 2026):** two findings, both fixed. Restoring an old backup would have given access back to administrators it was taken from, so grants are never restored. The guide counted unchanged refreshes only, although every change makes each installed copy read all of its application's dedications.

## 8. Remaining risks

| Risk | Effect | Plan |
|---|---|---|
| Strict rules may exceed Firestore's per-request limits | Smaller transactions or fewer languages | Measure in TASK-06 before building on it. If the limits cannot be met, I will bring you the case for a small server function, which needs the paid plan. |
| The free Firestore tier allows [50,000 reads a day](https://firebase.google.com/docs/firestore/quotas) across all your apps | Refreshes fail for the rest of the period, and apps keep showing cached content | Revision checks cut reads. Estimate real usage from your daily active users before production. |
| Public content can be read by anyone who has the app's ID | Published names are not secret | Publish only what may be public. Evaluate App Check in TASK-25. With decision D2, enforcing it would need extra work in the Kit. |
| Names of living people, especially with "for recovery", can be sensitive | Privacy complaint or removal request | Unpublishing removes the public record at once. Offline phones keep it until their next refresh, so TASK-18 also sets a maximum cache age. |
| CI runners are unavailable | iOS checks wait | See section 4. |

## 9. Change log

| Date | Change |
|---|---|
| 2026-12-25 | First version, for review |
| 2026-12-25 | Approved; TASK-01 started |

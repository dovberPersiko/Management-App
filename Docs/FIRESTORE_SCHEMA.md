# Firestore Schema

This is schema V1, which the checked-in rules enforce today. [Schema V2](FIRESTORE_SCHEMA_V2.md) replaces it in TASK-08 and TASK-09, and this document is removed then.

## Principles

- Document IDs are the domain IDs; IDs are not duplicated as fields.
- Administrative collections are private and retain operational metadata.
- Public collections are minimal projections. Active dedications may be staged beneath an absent application parent; the parent is the visibility gate. Inactive dedication projections are deleted rather than exposed with `isActive: false`.
- Language maps use normalized BCP 47 tags such as `en`, `he`, and `en-US` as keys.
- All real writes use Firestore `FieldValue.serverTimestamp()`. Dates shown below are resolved timestamp values.
- Display order is the tuple `(sortOrder, document ID)`. Multiple documents may be featured simultaneously.

The checked-in rules allow unauthenticated reads only from `publishedApps`. Administrative collections require an authenticated user whose matching `admins/{uid}` document has role `administrator` and `isActive: true`; clients cannot mutate administrator grants.

Rules use exact field allowlists, type checks, bounded text, canonical language-tag checks, and server-timestamp equality. Applications support at most five languages so every dynamic language-map entry can be validated within Firestore's rule-expression limit. Language tags are canonical BCP 47 values of at most 35 characters. Stable IDs are 1–128 ASCII characters, start with an alphanumeric character, and otherwise allow alphanumerics, `-`, `_`, and `.`. Application names and dedication titles/names are limited to 200 characters, type titles to 100, descriptions to 2,000, and bundle identifiers to 255. Translation maps must contain every application language; additional valid translations are allowed so language migrations can be staged while the public parent is hidden.

Application and dedication-type deletion is available only to authorized administrators through repositories that first verify no administrative dedication depends on the record. Firestore Rules require an application's public visibility gate to be removed atomically with its private document. Rules cannot prove arbitrary subcollections are empty, so repository preflight checks are part of the administrative integrity contract; production cleanup should still be reviewed.

## Administrative Collections

### `apps/{appId}`

| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `name` | string | yes | Administrator-facing name |
| `bundleIdentifier` | string | yes | Exact Apple bundle identifier |
| `supportedLanguages` | string array | yes | Unique normalized BCP 47 tags |
| `defaultLanguage` | string | yes | Must occur in `supportedLanguages` |
| `isActive` | boolean | yes | Controls whether a public app projection may exist |
| `activeDedicationCount` | integer | yes | Nonnegative counter updated atomically with dedication writes |
| `featuredDedicationCount` | integer | yes | Nonnegative counter updated atomically with dedication writes |
| `createdAt` | timestamp | yes | Server timestamp on create only |
| `updatedAt` | timestamp | yes | Server timestamp on every write |

### `apps/{appId}/dedications/{dedicationId}`

| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `typeId` | string | yes | References `dedicationTypes/{typeId}` |
| `translations` | map | yes | Language tag to `{title, name, description?}` |
| `isFeatured` | boolean | yes | No uniqueness constraint |
| `placements` | string array | yes | `splash`, `dedicationsScreen`, or both |
| `isActive` | boolean | yes | Inactive records have no public projection |
| `startDate` | timestamp | no | Inclusive activation boundary |
| `endDate` | timestamp | no | Exclusive deactivation boundary; later than start |
| `sortOrder` | integer | yes | Nonnegative primary ordering key |
| `createdAt` | timestamp | yes | Server timestamp on create only |
| `updatedAt` | timestamp | yes | Server timestamp on every write |

Each application owns an independent subcollection. The applications list reads the two counters from the parent documents and does not query dedication subcollections.

### `dedicationTypes/{typeId}`

Fields are `localizedTitles` (language-keyed string map), `sortOrder`, `isActive`, `createdAt`, and `updatedAt`. Types are documents, not an enum, so administrators can add types without shipping an app update.

Initial documents:

| ID | English | Hebrew | Order |
| --- | --- | --- | --- |
| `memorial` | Memorial | לעילוי נשמת | 0 |
| `recovery` | Recovery | לרפואה שלמה | 1 |
| `success` | Success | להצלחה | 2 |
| `merit` | Merit | לזכות | 3 |

### `admins/{userId}`

The document ID is the Firebase Authentication UID. Fields are `role` (`administrator`), `isActive`, `createdAt`, and `updatedAt`. Email and credentials remain in Firebase Authentication and are not duplicated in Firestore.

## Public Collections

### `publishedApps/{appId}`

Only active applications have a document. Fields are:

```json
{
  "schemaVersion": 1,
  "supportedLanguages": ["en", "he"],
  "defaultLanguage": "en",
  "publishedAt": "server timestamp"
}
```

### `publishedApps/{appId}/dedications/{dedicationId}`

Active dedications are projected even while their application is inactive so reactivation requires only an atomic parent write. Consumer reads still require the active application's parent visibility gate:

```json
{
  "schemaVersion": 1,
  "typeId": "memorial",
  "typeTitles": { "en": "Memorial", "he": "לעילוי נשמת" },
  "translations": {
    "en": { "title": "In memory of", "name": "Example Person" },
    "he": { "title": "לעילוי נשמת", "name": "ישראל ישראלי" }
  },
  "isFeatured": true,
  "placements": ["dedicationsScreen", "splash"],
  "sortOrder": 0,
  "publishedAt": "server timestamp"
}
```

Optional schedule fields are omitted when absent.

Public documents deliberately omit `isActive`, `createdAt`, `updatedAt`, bundle identifiers, administrator records, and other operational fields. Consumers reject unsupported `schemaVersion` values.

`typeTitles` is a public snapshot of the referenced dynamic type, allowing existing clients to render new type IDs. Type activation, ordering, and audit timestamps remain private. Updating a type title hides each affected public app parent, rewrites its staged dedication projections, and restores the parent only after the rebuild succeeds. This is fail-closed rather than partially exposing mixed titles.

## Publication and Atomicity

No Cloud Function is required. An authenticated admin client will use a Firestore write batch or transaction:

1. Create/update a dedication: write its administrative document and set or delete its public projection in the same atomic batch. If the app is visible, update the public parent `publishedAt` in that batch; otherwise the projection remains staged and unreadable.
2. Deactivate an app: update the private app and delete `publishedApps/{appId}` atomically. Future public rules must require the parent document to exist before child reads, immediately hiding orphaned children.
3. Reactivate or rebuild an app: while the public parent is absent, stage all child projections in bounded batches. The final atomic batch updates the private app and creates the public parent, acting as the visibility switch.
4. Change languages or perform a bulk rebuild: first remove the public parent, rebuild children, then recreate the parent. This favors consistency over uninterrupted visibility.

Batch sizes must stay below Firestore write and transform limits; large rebuilds are chunked while the parent remains absent. Never write the administrative document and its public projection in separate visible operations.

Security Rules enforce matching private/public application fields and exact dedication projections with `getAfter()`. Active dedication changes therefore require an atomic private/public batch, and app deactivation requires removing the public parent in the same batch. Rules cannot iterate an arbitrary collection to prove that every child was rebuilt; keeping the parent absent during staged rebuilds is the fail-closed boundary.

`createdAt` and `updatedAt` use server timestamps on create; updates preserve `createdAt` and replace `updatedAt`. Public projections replace `publishedAt` with a server timestamp on every publication.

## Queries and Indexes

`Backend/firestore.indexes.json` supports:

- active apps ordered by `name`;
- active or featured administrative dedications ordered by `sortOrder`;
- active dedication types ordered by `sortOrder`;
- public dedications filtered with `array-contains` on `placements`, ordered by `sortOrder`.

Firestore supplies the final document-path ordering through `__name__`, which makes equal `sortOrder` values deterministic. Schedule eligibility is evaluated client-side after the placement query because both dates are optional and a two-sided schedule query would complicate indexes and exclude missing fields. Translation maps and localized type-title maps, including public `typeTitles`, are exempt from indexing.

The emulator does not enforce composite indexes. Validate these queries against the staging project before production release.

## Emulator Seed

`Backend/seed/firestore-seed.json` contains one application, two simultaneously featured dedications, all four initial types, a local administrator record, and matching public projections. With the emulator running, load it from another terminal:

```sh
make firebase-seed
```

The seed script clears only the `demo-dedications-local` emulator database, refuses non-demo project IDs and non-loopback hosts, and then writes the fixture through the emulator REST API. Fixed fixture timestamps are used for reproducibility; application code must use server timestamps.

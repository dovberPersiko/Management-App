# Firestore Schema V2

The target design. The checked-in rules still enforce [V1](FIRESTORE_SCHEMA.md); TASK-08 writes the V2 rules and TASK-09 the client. No live project holds V1 data, so there is no migration.

## Principles

- Document IDs are the domain IDs and are not repeated as fields.
- Public documents are minimal copies. They never hold drafts, statuses, counters, audit dates, bundle identifiers or administrator data.
- A dedication names its type by `typeId` only. Type names live in one public catalog.
- The private and public side of a change are written in one transaction, and the rules check them against each other.
- Counters change only together with the document that justifies them.
- Times are server timestamps in UTC. Schedule eligibility is decided by the client.
- No code path translates or transliterates names.

## Where each requirement lives

| Requirement | Collection or field |
| --- | --- |
| Multiple applications | `apps/{appId}`, `publishedApps/{appId}` |
| Multiple languages per application | `supportedLanguages`, `defaultLanguage`, `translations` |
| Application-specific dedications | `apps/{appId}/dedications` |
| Dynamic dedication types | `dedicationTypes`, `publishedDedicationTypes` |
| Public and private separation | the `published…` collections |
| Draft and published content | `draft`, `published`, `status` |
| Scheduling | `startDate`, `endDate` |
| Featured content and placement | `isFeatured`, `placements` |
| Ordering | `sortOrder` |
| Reference counters | `dedicationCount`, `referenceCount` |
| Soft deletion | `deletedAt` |
| Presentation settings | `presentation` |
| Unique bundle identifiers | `bundleIdentifiers` |
| Dedications shared between applications | `sharedDedications`, built in TASK-23 |

## Limits

| Value | Limit |
| --- | --- |
| Languages per application, type or dedication | 5 |
| Language tag | BCP 47, 35 characters |
| Stable ID | 128 ASCII characters |
| Application name, dedication title and name | 200 UTF-16 units |
| Type title | 100 UTF-16 units |
| Description | 2,000 UTF-16 units |
| Bundle identifier | 255 characters |
| Featured limit setting | 1 to 20, or absent |
| Records renumbered in one transaction | 8 |

Rules count UTF-16 units, so Hebrew vowel points count as characters. The largest dedication record (five languages, two versions) is about 50 KB, far below the 1 MiB document limit.

## Private collections

Only an active administrator can read or write them.

### `admins/{uid}`

`role` (`administrator`), `isActive`, `createdAt`, `updatedAt`. Clients can read their own document and never write it.

### `apps/{appId}`

| Field | Type | Notes |
| --- | --- | --- |
| `name` | string | |
| `bundleIdentifier` | string | Reserved in `bundleIdentifiers` |
| `supportedLanguages` | array | Unique tags |
| `defaultLanguage` | string | In `supportedLanguages`; fixed while `dedicationCount` > 0 |
| `isActive` | boolean | A public document exists only while true |
| `presentation` | map | `showsTypeTitle`, `showsDescription`, optional `featuredLimit` |
| `dedicationCount` | integer | Every record, including soft-deleted ones |
| `lastDedication` | string | The record that justified the last count change |
| `createdAt`, `updatedAt` | timestamp | A count change leaves them alone |

### `apps/{appId}/dedications/{dedicationId}`

| Field | Type | Notes |
| --- | --- | --- |
| `status` | string | `draft`, `published`, `unpublished`, `archived` |
| `draft` | map | Content, below |
| `published` | map | Absent until first published |
| `sortOrder` | integer | 0 or more |
| `deletedAt` | timestamp | Present only while soft-deleted |
| `revision` | integer | +1 for a content or state change, unchanged by reordering |
| `createdAt`, `updatedAt` | timestamp | |

Content holds `typeId`, `translations` (language to `title`, `name`, optional `description`), `isFeatured`, `placements` (`splash`, `dedicationsScreen`) and optional `startDate` and `endDate`. The start is inclusive, the end exclusive and later than the start.

A draft needs text in at least one of the application's languages. Publishing needs the default language. Removing a language from an application leaves stored text in place; the next edit of that draft drops it.

Status moves as in `PublicationStatus`: draft to published or archived; published to published, unpublished or archived; unpublished to published or archived; archived to draft. Restoring a soft-deleted published record makes it unpublished.

### `dedicationTypes/{typeId}`

| Field | Type | Notes |
| --- | --- | --- |
| `localizedTitles` | map | Language to title, at least one |
| `sortOrder` | integer | |
| `isActive` | boolean | Only an active type can gain a reference |
| `archivedAt` | timestamp | Optional. Hidden from administrator lists; implies `isActive: false` |
| `referenceCount` | integer | Records whose draft or published version uses the type, each counted once |
| `lastReference` | map | `appId`, `dedicationId` of the record that justified the last count change |
| `createdAt`, `updatedAt` | timestamp | A count change leaves them alone |

A type is deleted only when `referenceCount` is 0.

### `bundleIdentifiers/{bundleId}`

`appId`. The document ID is the bundle identifier in lower case, so two applications cannot differ only by letter case.

## Public collections

Anyone can read them. Only an administrator writes them.

| Path | Read | Fields |
| --- | --- | --- |
| `publishedApps/{appId}` | get by ID, no listing | `schemaVersion`, `supportedLanguages`, `defaultLanguage`, `presentation`, `revision` |
| `publishedApps/{appId}/dedications/{id}` | get and list while the parent exists | `schemaVersion`, the published content, `sortOrder`, `publishedAt` |
| `publishedDedicationTypes/{typeId}` | get and list | `schemaVersion`, `localizedTitles`, `sortOrder` |
| `publishedCatalog/current` | get | `schemaVersion`, `revision` |

`schemaVersion` is 2. A public dedication exists exactly when its record is `published` and not deleted. A future start date does not hide it from the server: clients receive it early and show it from that date.

The catalog keeps every type, including inactive ones, so existing dedications keep their labels.

### Revisions

`revision` is a server timestamp. It replaces a counter: the rules can require it to equal the time of the write, and clients only compare it for change.

- `publishedApps/{appId}.revision` changes with every write to that application's public dedications or settings.
- `publishedCatalog/current.revision` changes with every write to the public type catalog.

A client reads these two documents first and lists dedications or types only when a revision differs from its cache.

## Transactions

| Change | Documents written |
| --- | --- |
| Create or edit an application | app, bundle reservation when the identifier changes, public app while active |
| Delete an application | app, bundle reservation, public app. Needs `dedicationCount` 0 |
| Create a draft or a copy | record, app count, type count |
| Save a draft | record, up to two type counts |
| Publish | record, public dedication, public app, up to one type count |
| Unpublish, archive, soft-delete | record, public dedication, public app |
| Restore, unarchive | record |
| Delete permanently | record, app count, up to two type counts |
| Move | record, public dedication and public app when published |
| Create or edit a type | type, public type, catalog |
| Delete a type | type, public type, catalog |

While an application is inactive it has no public document, and its public dedications stay in place, unreadable. Reactivating creates the public document with a new revision, so nothing has to be rebuilt.

### Ordering

Positions start 1,024 apart, with document ID as the tie-breaker. A move takes the middle of the gap. When there is no gap, the list is renumbered above its current highest position, from the last record to the first, eight records per transaction. Every step keeps the order, so an interrupted renumbering leaves a correct list. Soft-deleted records take no part.

## Queries and indexes

The queries are: applications by `name`, the records of one application by `sortOrder`, types by `sortOrder`, and all public dedications of one application by `sortOrder`. Filtering by status, type and placement happens on the device. No composite index is needed. `translations`, `draft.translations`, `published.translations` and `localizedTitles` are exempt from indexing.

## Measurements

[Security Rules allow](https://firebase.google.com/docs/firestore/quotas) 1,000 expressions per request, 10 document reads per written document, and 20 per transaction. A [prototype of the dedication rules](../Backend/rules-tests/schema-v2-prototype/dedications.rules) measured each transaction in the emulator with five languages and texts of maximum length. Run `make firebase-measure-schema` to repeat it. `measure.test.mjs` keeps every transaction passing as part of the rules tests.

| Transaction | Expressions left (of 1,000) | Document reads left (of 10) |
| --- | --- | --- |
| Create a draft | 300 | 7 |
| Publish for the first time | 575 | 8 |
| Save a draft that changes the type of a published record | 105 | 6 |
| Publish a draft that changes the type | 505 | 7 |
| Soft-delete a published record | 685 | 9 |
| Restore | 740 | 9 |
| Delete permanently a record with two types | 825 | 5 |
| Move a published record | 670 | 9 |

The figures are for the most constrained written document of each transaction.

What the measurements decided:

- **The expression budget applies to each written document**, not to the whole transaction. Eight writes that each used almost all of it passed.
- **Validation must stay flat.** The first prototype exceeded the budget on two transactions. It now checks a translation key against the application's languages instead of matching a language tag pattern, counts types only for the change that happened, and skips the public comparison when nothing public changed.
- **Five languages is the maximum.** Each language costs about 60 expressions on a draft save, so a sixth would leave only 45 of the tightest transaction's budget for the real rules.
- **Renumbering uses 8 records per transaction.** Each record adds two document reads (record and public copy), next to the two shared ones, so the documented limit of 20 allows nine. The emulator accepted 60, apparently because it does not count documents that the transaction itself writes. We do not rely on that.

The emulator is not the production service. Check the tightest transaction and a renumbering batch on the staging project before TASK-08 is marked done.

## Not prototyped

Application, type and catalog writes are small and follow the V1 patterns; TASK-08 covers them. Shared dedications (TASK-23) need their own measurement: they have no single application to check language tags against.

# DedicationsKit

A client app reads its published dedications through `DedicationsClient`. The Kit has no
external dependencies: it calls Firestore's REST API and never signs in, so the app does not add
Firebase.

```swift
let client = DedicationsClient(
    configuration: DedicationsConfiguration(
        projectID: "your-project-id",
        apiKey: "the project's web API key",
        applicationID: try ApplicationID("the ID in the administrator app")
    )
)

let cached = await client.content()       // At once, without the network.
let fresh = try await client.refresh()    // At launch and on returning to the foreground.
```

`updates()` gives the current content and then every change. 

## Adding it to an app

1. In Xcode, add the package `https://github.com/dovberPersiko/Management-App` and link the
   products `DedicationsKit` and `DedicationsDomain`. It needs iOS 17 or later and downloads
   nothing else. Until the first version is tagged, depend on a commit. While the repository is
   private, Xcode must be signed in to a GitHub account that can read it.
2. In the administrator app, create the application and copy its **ID** from its details.
3. Take the project ID from the Firebase console, under **Project settings**, and an API key as in
   [OPERATIONS.md](OPERATIONS.md#api-key-for-client-apps).
4. Create one `DedicationsClient`, as above, with `import DedicationsKit` and
   `import DedicationsDomain`.
5. Show `DedicationsContainer`, or `DedicationsViewController` in UIKit.
6. In the administrator app, publish one dedication, and check that the app shows it, also after
   going offline and opening it again.

## What is shown

```swift
let selection = await client.selection(for: .dedicationsScreen)
selection.featured     // Shown prominently.
selection.regular      // Everything else.
selection.nextChange   // When something next starts or ends.

// Or follow it: a new selection after each refresh that changes it, and at each start and end.
for await selection in await client.selections(for: .dedicationsScreen) { show(selection) }
```

- A dedication shows from its start time up to, not including, its end time.
- Its text is in the requested language, else a broader form of it (`en-US` to `en`), else the
  application's default. With none of them it is hidden. Without a configured language the Kit
  uses the first of the device's languages that the application supports.
- The type label is in the same language as the text. It is left out when the application hides
  labels, when the type is missing or has no name in that language, and when it only repeats the
  heading.
- The order is the administrator's, then the identifier. Featured dedications over the
  application's limit join the others.
- Unpublished, archived and deleted dedications are never public. An inactive type keeps its
  label on the dedications that have it.

## Views

```swift
DedicationsContainer(client: client, placement: .dedicationsScreen)
    .dedicationRowStyle(.card)
```

- `DedicationsContainer` loads, refreshes on returning to the foreground and while it stays open,
  and follows starts and ends. Give it your own views for the dedications and for having none, or use its list.
- `DedicationsListView`, `FeaturedDedicationsView` and `DedicationRow` are the parts.
- A `DedicationRowStyle` changes the look, including fonts and colors. `.plain` and `.card` are
  built in. The row itself sets the direction and reads as one VoiceOver sentence.
- UIKit apps use `DedicationsViewController`.
- With views of your own, use `DedicationsModel`, or the client directly.

`Examples/KitSample` holds a SwiftUI and a UIKit sample (`make samples`).

## Refresh behavior

- Two small documents are read first. Dedications and types are downloaded only when their
  revision differs from the cached one.
- A refresh within `minimumRefreshInterval` of the last one (15 minutes by default) is skipped
  unless forced.
- Calls made while a refresh runs share its result.
- When a refresh fails, the cached content stays. Failures are `RepositoryError`.
- When the application is inactive or unknown, the cache is cleared and the content is `nil`.

## Data from a newer system

| What the Kit finds | What happens |
| --- | --- |
| A dedication or a type in a newer schema version | It is left out, and the others keep updating |
| An application or catalog in a newer schema version, or any unreadable document | The refresh fails with `invalidData`, and the cache stays |
| A placement it does not know | The placement is ignored. A dedication with no other is skipped |
| A type that is not in the catalog | The dedication is kept without a type title |

## Versioning

Releases follow [semantic versioning](https://semver.org), as tags `MAJOR.MINOR.PATCH` that
Swift Package Manager reads. Before 1.0.0, a minor version may break the API. No version has been
released yet.

The public API is that of the `DedicationsKit` and `DedicationsDomain` products. CI compares
each pull request with its base branch (`make kit-api-check`). A break that is meant is added to
`Scripts/kit-api-breakage-allowlist.txt`, where the review sees it.

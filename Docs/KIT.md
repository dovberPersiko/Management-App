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

`updates()` gives the current content and then every change. Deciding which dedications to show
now, and ready-made views, come in later tasks.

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

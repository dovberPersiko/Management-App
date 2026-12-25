# Firebase Environment Setup

## Safety Boundary

This repository contains no Firebase credentials and has not been connected to a live project. Never commit service-account keys, CLI tokens, or `GoogleService-Info.plist`. Apple configuration plists identify an app and project but do not grant administrative access; they are still kept local here to prevent environment mix-ups.

Do not enable billing, paid Firestore features, extensions, Cloud Functions, or other paid services without explicit approval. Do not deploy to production without explicit approval. The checked-in rules permit public reads only from `publishedApps`; all administrative paths require an active administrator grant.

## Prerequisites

Install Node.js, Firebase CLI, and Java 11 or newer. Node.js and Java are already available on the current development machine; Firebase CLI is not.

```sh
npm install --global firebase-tools
firebase --version
firebase login
```

Login is required for live project management, not for the local `demo-` emulator project. Do not generate or store a CI token for local development.

## Environment Matrix

| Environment | Xcode configuration | Firebase project | Apple configuration file |
| --- | --- | --- | --- |
| Local | `Debug` | `demo-dedications-local` emulators | none needed |
| Staging | `Staging` | `.firebaserc` alias `staging` | `Config/Firebase/Staging/GoogleService-Info.plist` |
| Production | `Release` | `.firebaserc` alias `production` | `Config/Firebase/Production/GoogleService-Info.plist` |

Staging and production must never share a Firebase project, Auth tenant, Firestore database, or Apple configuration plist.

A build phase (`Scripts/copy-firebase-config.sh`) bundles exactly one file. `Debug` and `Staging` read only the `Staging` folder, and the build fails if that file names the production project, or if neither `.firebaserc` nor the production plist says which project that is. A `Debug` build can be pointed at staging with `DEDICATIONS_USE_CONFIGURED_FIREBASE=1`; it cannot reach production. Signed `Staging` and `Release` builds fail when their file is missing. The plists are ignored by Git.

The admin app's bundle identifier is `com.example.DedicationsAdmin` in `Release` and `com.example.DedicationsAdmin.staging` in `Debug` and `Staging`. Both are placeholders.

## Local Emulator Suite

The local project ID is `demo-dedications-local`. A `demo-` ID has no live resources, so accidental non-emulated calls fail instead of reaching development or production.

```sh
make firebase-emulators
```

This starts Firestore on `127.0.0.1:8080`, Authentication on `127.0.0.1:9099`, and Emulator Suite UI on `127.0.0.1:4000`. The first run downloads emulator binaries. Run `make firebase-validate` to start Firestore briefly and verify that the CLI can load the checked-in rules and indexes.

Install and run the authorization tests with:

```sh
make firebase-rules-install
make firebase-rules-test
```

To start the emulators with the demo data already loaded, in one command:

```sh
make firebase-dev
```

With emulators that are already running, `make firebase-seed` reloads the data.

The seed holds two applications: Demo Prayers (English and Hebrew) and Hebrew Community (Hebrew only). Seeding clears and reloads only the local demo database. The seed script, the rules tests and the Swift integration tests refuse any project other than `demo-dedications-local`. It does not create an Authentication emulator user; `admins/local-admin` is a Firestore schema fixture whose document ID demonstrates the required UID relationship.

Debug builds use a non-secret `demo-dedications-local` configuration and connect both SDKs to the local emulators before their first use. No `GoogleService-Info.plist` is needed for this default local mode:

```swift
Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
Firestore.firestore().useEmulator(withHost: "127.0.0.1", port: 8080)
```

To test a Debug build against the staging Firebase project, put its untracked `GoogleService-Info.plist` in `Config/Firebase/Staging/` and set `DEDICATIONS_USE_CONFIGURED_FIREBASE=1` in the scheme environment. Release builds always require configured Firebase project credentials.

These addresses work for the iOS Simulator. Physical devices require the Mac's LAN address and an intentionally exposed emulator host; do not expose emulator ports on an untrusted network.

## Create Staging and Production Projects

Perform these steps manually in the Firebase console twice, once for staging and once for production:

1. Create two distinct Firebase projects with unmistakable names, such as `dedications-staging` and `dedications-production`.
2. Keep both projects on the no-cost plan. Decline Google Analytics unless it is separately required and approved.
3. Open **Databases & Storage > Firestore**, create the `(default)` database in Native mode, and select **Production mode** so access starts deny-all.
4. Choose the database location deliberately. The location affects latency and cannot be casually changed later; use the same approved region strategy in both environments.
5. Open **Security > Authentication > Sign-in method** and enable only **Email/Password** for administrators. Do not enable anonymous authentication.
6. Do not create service-account keys. Firebase Apple SDKs use client configuration plus Security Rules, never privileged backend credentials.

Creating Firestore enables a Google API. Confirm the console still shows the approved no-cost plan before continuing. Features such as additional databases, backups, point-in-time recovery, TTL deletion, and extensions are outside this task.

## Configure CLI Project Aliases

Copy the example and replace both placeholders with actual Firebase project IDs:

```sh
cp .firebaserc.example .firebaserc
firebase projects:list
firebase use staging
```

The local `.firebaserc` is ignored. Its aliases must remain exactly `staging` and `production`. Prefer explicit project flags for any live command:

```sh
firebase deploy --only firestore --project staging
```

That command is documented for future use; do not run it until rules tests exist and deployment is approved. A production deployment would use `--project production` and requires separate explicit approval.

## Deploy to Staging From CI

`.github/workflows/deploy-staging.yml` deploys the Firestore rules and indexes to staging. It is started by hand, runs the rules tests first, and uses Workload Identity Federation, so no service-account key exists. There is no production deployment workflow.

Set it up once, after the staging project exists:

1. In the staging project's Google Cloud console, create a service account for deployment. Grant it **Firebase Rules Admin**, **Cloud Datastore Index Admin**, **Service Usage Consumer** and **Firebase Viewer**. Create no key.
2. Under **IAM & Admin > Workload Identity Federation**, create a pool with an OpenID Connect provider for `https://token.actions.githubusercontent.com`. Map `google.subject` to `assertion.sub` and `attribute.repository_id` to `assertion.repository_id`, and set the condition `assertion.repository_id == '1472140743' && assertion.environment == 'staging'`. The number is this repository's ID, which survives a rename.
3. On the service account, grant **Workload Identity User** to the pool's principals with that `repository_id`.
4. In the GitHub repository, create an environment named `staging` and limit it to the default branch. Only jobs in this environment can get credentials, so this limit is what keeps other branches out.
5. Add the repository variables `FIREBASE_STAGING_PROJECT_ID`, `GCP_WORKLOAD_IDENTITY_PROVIDER` (the provider's full resource name) and `GCP_DEPLOY_SERVICE_ACCOUNT` (its email). Add `FIREBASE_PRODUCTION_PROJECT_ID` once production exists, so that the workflow can refuse it.

The project ID must contain `staging`, or the workflow stops. Start a deployment from the repository's **Actions** tab, under **Deploy to staging**.

## Administrators

Clients cannot create or change an administrator record. A project owner does it with `Backend/admin/manage-admins.mjs`, which uses the owner's `gcloud` sign-in and no key file.

Anyone can register an email address through the public Authentication API, even though the admin app has no sign-up screen. Such an account gets no access without a grant. To stop registrations, turn off **Enable create (sign-up)** under **Authentication > Settings > User actions**.

1. In the Firebase console, create the account under **Authentication > Users**.
2. Sign in with `gcloud auth login`.
3. Grant access, repeating the project ID to confirm the target:

```sh
node Backend/admin/manage-admins.mjs grant --project <project-id> --confirm <project-id> --email <email>
```

`grant` refuses a new administrator whose account has already signed in, because a stranger may have registered the address first. If you created the account yourself and it has signed in since, check its creation date in the console and add `--allow-used-account`.

`revoke` takes the same project and address. It takes effect on the administrator's next request and returns an open admin app to the sign-in screen. Add `--disable` to also stop the account from signing in. `list` shows every grant.

With the emulators running, use `--project demo-dedications-local --emulator` instead of `--confirm`.

## Register Apple Applications

Register every bundle identifier separately in both Firebase projects:

1. In **Project settings > Your apps**, choose **Add app**, then select iOS.
2. Enter the exact, case-sensitive bundle identifier. Confirm it before registration because Firebase does not allow changing it afterward.
3. Register the admin app in each environment after replacing the placeholder `com.example.DedicationsAdmin` bundle identifier.
4. Register each consumer iOS application in each environment using its published bundle identifier.
5. Download the distinct `GoogleService-Info.plist` for every app/environment pair.
6. Store plists outside Git, in the folder of their environment under `Config/Firebase/` for the admin app. Never copy a production plist into the staging folder.
7. The package pins Firebase Apple SDK `13.3.0` and links only Core, Authentication, and Firestore into `DedicationsData`.

No Apple applications were registered during this task because project access and final bundle identifiers were unavailable.

## Rules and Indexes

- `Backend/firestore.rules` requires an active `admins/{uid}` grant for private paths and allows unauthenticated reads only of the `published…` collections.
- `Backend/firestore.indexes.json` exempts the text maps from indexing. The documented queries need no composite index.
- Rules must distinguish authenticated administrators from public readers using server-verifiable authorization, not UI state.
- Add indexes only for implemented and tested queries; speculative indexes create maintenance cost and can hide a poor schema.
- Test all allowed and denied paths with the Emulator Suite before any development deployment.

See [Administrator Authentication and Authorization](ADMIN_AUTHORIZATION.md) for trusted grant and revocation procedures.

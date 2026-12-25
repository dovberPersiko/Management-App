# Operations

How to deploy, back up, roll back, migrate, watch and release the system. Setting up the Firebase
projects is in [FIREBASE_SETUP.md](FIREBASE_SETUP.md). Administrators are in
[ADMIN_AUTHORIZATION.md](ADMIN_AUTHORIZATION.md).

**Nothing here has run against a live project yet.** The deployment, rollback and restore steps
must be rehearsed on staging before production depends on them.

## Deploying

Production deployment needs the owner's explicit approval, every time.

| What | Staging | Production |
| --- | --- | --- |
| Firestore rules and indexes | The **Deploy to staging** workflow | By hand, by the project owner |
| Admin app | `Staging` configuration | `Release` configuration |
| Client apps | Point `projectID` at staging | Point `projectID` at production |

There is no production workflow. To deploy rules and indexes to production:

1. Deploy the same commit to staging and check it there.
2. Back up production (below).
3. From a clean checkout of that commit:

```sh
make firebase-rules-install
make firebase-rules-test
npm --prefix Backend/rules-tests exec --offline -- firebase deploy \
    --config "$PWD/firebase.json" --only firestore --project production
```

4. Write down the commit, so that a rollback has a target.
5. Open the admin app, save a draft, publish it, and check that a client app shows it.

The `production` alias comes from the local `.firebaserc`.

## Backup and restore

`Backend/admin/backup-firestore.mjs` copies every document to a JSON file. It works on the free
plan and uses the owner's `gcloud` sign-in, not a key file.

```sh
gcloud auth login
mkdir -p backups
node Backend/admin/backup-firestore.mjs backup --project <project-id> --confirm <project-id> \
    --file backups/<project-id>-$(date +%F).json
```

- Back up before every production deployment and migration, and on a regular day each week.
- Do not edit in the admin app while it runs: the file is not a snapshot of one instant.
- The file holds drafts and names. Keep it encrypted and outside the repository. Git ignores
  `backups/`.
- It costs about two reads for each document, out of the daily quota.
- Administrator grants are saved but never restored, because an old backup would give access back
  to people it was taken from.
- Authentication accounts are not in it. `firebase auth:export` saves those separately.

**Restore** writes a file into a database that holds nothing but administrator grants, and refuses
any other:

```sh
node Backend/admin/backup-firestore.mjs restore --project <project-id> --confirm <project-id> \
    --file backups/<file>.json
```

To replace the data of a live project, restore into that same project. Released client apps
have its ID built in.

1. Back up the current state, even if it is wrong.
2. In the console, under **Firestore > Rules**, publish rules that deny everything
   (`match /{document=**} { allow read, write: if false; }`), and wait a few minutes. Client apps
   then get a failed refresh and keep what they show. **Without this step they would see the application as missing
   and clear their cache.**
3. Delete the data, administrator grants included. This cannot be undone:
   `firebase firestore:delete --all-collections --project <project-id>`
4. Restore. If it stops halfway, repeat from step 3.
5. Grant the administrators again with `manage-admins.mjs`. Accounts that have signed in need
   `--allow-used-account`.
6. Deploy the real rules again.

After restoring into a **different** project, also deploy rules and indexes, create the
administrator accounts and grant them.

Google's [scheduled backups](https://firebase.google.com/docs/firestore/backups) are automatic
and restore into a new database, but need the paid Blaze plan. Do not enable it without approval.

## Rollback

| What broke | How to go back |
| --- | --- |
| Rules or indexes | Check out the last good commit and deploy it, with the steps above. For rules alone, the Firebase console also keeps earlier versions under **Firestore > Rules** |
| Admin app | Install the earlier TestFlight build. It must still match the rules |
| Client app or Kit | Pin the earlier Kit version and ship an app update. An installed app cannot be rolled back |
| One dedication | Unpublish it, or edit and publish it again |
| Much of the data | Restore a backup |

Client apps keep their last good content when a refresh fails, so a rules mistake that denies
reads does not empty them.

## Changing the schema

Public documents carry `schemaVersion`, now 2. Released client apps stay in use for a long time,
so what they read changes slowly.

- **Adding an optional field** needs no new version: released Kits ignore it. The rules list the
  allowed fields exactly, so deploy the rules before the admin app writes the field.
- **Changing or removing a public field** needs a new version:
  1. Release a Kit that reads both versions, and ship it in the client apps.
  2. Wait until few installs are left on older builds.
  3. Back up, deploy rules that accept both, and rewrite the documents with a script that is
     tested on the emulators and rehearsed on staging.
  4. Release the admin app that writes the new version, then tighten the rules.

An older Kit leaves out a dedication or type in a newer version. A newer application or catalog
document makes its refresh fail, and it keeps what it has ([KIT.md](KIT.md)).

## Monitoring and errors

- **Usage.** Check **Firestore > Usage** in the console. The free plan allows 50,000 document
  reads a day ([pricing](https://firebase.google.com/docs/firestore/pricing)). A client refresh
  with nothing new costs two, and every launch refreshes at least once, so all apps together have
  room for at most 25,000 launches a day. After a change, every installed copy of that
  application also reads all of its public dedications once: 1,000 copies and 40 dedications make
  40,000 reads. Beyond the quota, refreshes fail until it resets: installed apps show their cache and new
  installs show nothing. Raising `minimumRefreshInterval` lowers the use.
- **Admin app crashes.** Xcode's Organizer shows crashes from TestFlight and App Store builds,
  with no added SDK. Consider Crashlytics only if that is not enough.
- **Client apps.** The Kit's views stay quiet when a refresh fails. An app that wants to record
  failures calls `refresh()` itself and catches the `RepositoryError`.
- **Deployments.** A failed staging deployment shows in the repository's **Actions** tab.

## Releases and CI

- CI runs on every pull request: secret scan, rules and script tests, Swift tests on Linux with
  the Kit's API check, and the iOS build and tests.
- **Kit:** merge, run `make kit-api-check BASELINE=<last tag>`, then tag `MAJOR.MINOR.PATCH`. A
  tag versions the whole repository.
- **Admin app:** raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, run
  `make project`, archive the `Release` configuration and upload it to TestFlight. This needs the
  final bundle identifier and an App Store Connect record.

## Security features to consider

| Feature | Recommendation | Why |
| --- | --- | --- |
| Two-factor sign-in on the Google account that owns the Firebase projects | **Now** | That account can read and change everything, whatever the rules say |
| Two-factor sign-in in the admin app | When a second administrator joins | [TOTP](https://firebase.google.com/docs/auth/ios/totp-mfa) needs the Identity Platform upgrade, verified email addresses, and new sign-in screens. Check price and limits before upgrading |
| Separate roles | Later | With one administrator there is nothing to separate. Each role adds rules and tests |
| Invitations | Later | `manage-admins.mjs` covers a few administrators |
| Audit trail | Later | The rules of some transactions are close to their [limit](FIRESTORE_SCHEMA.md#measurements), so a log written by clients may not fit. Weekly backups show what changed |
| App Check | **Do not enforce yet** | Enforcement covers all of Firestore. The Kit sends no App Check token, so every client app would be cut off |

Before App Check can be enforced, the Kit has to accept a token from the host app and every
client app has to ship with it.

## API key for client apps

The Kit calls the REST API with a web API key and sends no bundle identifier. Use a key that is
restricted to the Cloud Firestore API, **without** an iOS application restriction, or every
request is refused. The key is not a secret: the rules decide what can be read.

# Administrator Authentication and Authorization

## Security Model

Firebase Authentication verifies an email/password identity. Firestore rules separately require an active `admins/{uid}` document with:

```json
{
  "role": "administrator",
  "isActive": true,
  "createdAt": "server timestamp",
  "updatedAt": "server timestamp"
}
```

The UID must exactly match the Firebase Authentication user UID. The app has login and logout only: it exposes no registration or administrator-grant API. Firestore denies every client create, update, or delete on `admins`, including writes to the caller's own record.

## Grant Access

Use `Backend/admin/manage-admins.mjs`, as described in [Firebase Environment Setup](FIREBASE_SETUP.md#administrators). To do the same by hand, repeat these steps independently in staging and production:

1. In Firebase Console, open **Authentication > Users** and create an email/password user. Use an individual account, not shared credentials.
2. Copy the generated UID.
3. In **Firestore**, create `admins/{uid}` with the fields above. Perform this only through the trusted Firebase Console or a reviewed privileged backend. Never put Admin SDK credentials in an iOS app.
4. Ask the administrator to sign in. The app forces a token refresh and reads the authorization record from the server before exposing administrative UI.

Enable Firebase Authentication email-enumeration protection and a strong password policy. Account creation, password reset, and role changes remain operator workflows until a trusted invitation service exists.

## Revoke Access

Set `admins/{uid}.isActive` to `false` or delete the document, then disable the corresponding Authentication user. Rules consult the authorization document on every protected request, so removing the grant blocks administrative data even if an old ID token remains on a device. Disabling the Authentication user also prevents future login and token refresh.

For urgent revocation, do both steps. Deleting only the Auth user is weaker while an issued token remains valid; deleting only the Firestore grant blocks data but leaves the account able to authenticate.

## Local Verification

```sh
make firebase-rules-install
make firebase-rules-test
```

The suite starts the Authentication and Firestore emulators and verifies authorized, non-administrator, unauthenticated, public-read, denied-write, schema-validation, ownership, atomic-publication, self-grant, logout, and revocation paths. Debug builds use the local emulators by default. Set `DEDICATIONS_USE_CONFIGURED_FIREBASE=1` in the Debug scheme only when testing the staging Firebase project with its local `GoogleService-Info.plist`.

No production deployment is part of this task.

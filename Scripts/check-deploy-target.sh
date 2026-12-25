#!/bin/bash
# Fails unless STAGING_PROJECT_ID names a Firebase project that is safe to deploy to as staging.
set -euo pipefail

staging="${STAGING_PROJECT_ID:-}"
production="${PRODUCTION_PROJECT_ID:-}"

fail() {
    echo "error: $1" >&2
    exit 1
}

[[ -n "$staging" ]] || fail "set the repository variable FIREBASE_STAGING_PROJECT_ID."
[[ "$staging" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]] || fail "$staging is not a Firebase project ID."
[[ "$staging" != demo-* ]] || fail "$staging is a demo project, which has nothing to deploy to."
[[ "$staging" == *staging* ]] || fail "$staging does not name itself as staging."
[[ "$staging" != "$production" ]] || fail "staging and production are the same project."
echo "Deploying to $staging."

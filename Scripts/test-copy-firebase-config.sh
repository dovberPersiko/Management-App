#!/bin/bash
# Tests Scripts/copy-firebase-config.sh with throwaway fixtures.
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/copy-firebase-config.sh"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
failures=0

plist() {
    mkdir -p "$root/Config/Firebase/$1"
    printf '<plist><dict>\n<key>PROJECT_ID</key>\n<string>%s</string>\n</dict></plist>\n' "$2" \
        >"$root/Config/Firebase/$1/GoogleService-Info.plist"
}

# usage: expect <status> <description> <environment> <configuration> <signing>
expect() {
    env SRCROOT="$root" TARGET_BUILD_DIR="$root/build" UNLOCALIZED_RESOURCES_FOLDER_PATH=App.app \
        DEDICATIONS_FIREBASE_ENVIRONMENT="$3" CONFIGURATION="$4" CODE_SIGNING_ALLOWED="$5" \
        bash "$script" >/dev/null 2>&1
    local status=$?
    if [[ $status -eq $1 ]]; then echo "ok - $2"; else
        echo "not ok - $2 (exit $status)"
        failures=$((failures + 1))
    fi
}

bundled="$root/build/App.app/GoogleService-Info.plist"

expect 0 "Debug builds without a configuration" Staging Debug YES
expect 1 "signed Release builds require a configuration" Production Release YES
expect 0 "unsigned Release builds compile without one" Production Release NO

plist Staging demo-staging
plist Production demo-production
expect 0 "Debug bundles the staging configuration" Staging Debug YES
grep -q demo-staging "$bundled" || { echo "not ok - wrong file bundled"; failures=$((failures + 1)); }

plist Staging demo-production
expect 1 "Debug rejects the production project in the staging folder" Staging Debug YES
[[ ! -f "$bundled" ]] || { echo "not ok - stale file left"; failures=$((failures + 1)); }

rm "$root/Config/Firebase/Production/GoogleService-Info.plist"
printf '{"projects":{"production": "demo-production"}}\n' >"$root/.firebaserc"
expect 1 "Debug rejects the production alias from .firebaserc" Staging Debug YES

printf '{"projects":{"production": "replace-with-production-project-id"}}\n' >"$root/.firebaserc"
expect 1 "the placeholder from .firebaserc.example is not a production project" Staging Debug YES

rm "$root/.firebaserc"
expect 1 "a configuration that cannot be compared with production is rejected" Staging Debug YES

exit $((failures > 0))

#!/bin/bash
# Copies the Firebase configuration of the selected build configuration into the app bundle.
# Debug and Staging builds read only Config/Firebase/Staging, so they never bundle the
# production file.
set -euo pipefail

plist_project_id() {
    tr -d '\n' <"$1" |
        sed -n 's/.*<key>PROJECT_ID<\/key>[[:space:]]*<string>\([^<]*\)<\/string>.*/\1/p'
}

environment="${DEDICATIONS_FIREBASE_ENVIRONMENT:?is not set}"
config_root="$SRCROOT/Config/Firebase"
source_plist="$config_root/$environment/GoogleService-Info.plist"
destination="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/GoogleService-Info.plist"

rm -f "$destination"

if [[ ! -f "$source_plist" ]]; then
    # Debug builds use the emulators, and unsigned builds only check compilation.
    if [[ "$CONFIGURATION" == "Debug" || "${CODE_SIGNING_ALLOWED:-YES}" == "NO" ]]; then
        echo "note: no $environment Firebase configuration; none bundled."
        exit 0
    fi
    echo "error: missing $source_plist" >&2
    exit 1
fi

project_id="$(plist_project_id "$source_plist")"
if [[ -z "$project_id" ]]; then
    echo "error: $source_plist has no PROJECT_ID (it must be an XML plist)." >&2
    exit 1
fi

if [[ "$environment" != "Production" ]]; then
    production_ids=""
    if [[ -f "$config_root/Production/GoogleService-Info.plist" ]]; then
        production_ids="$(plist_project_id "$config_root/Production/GoogleService-Info.plist")"
    fi
    if [[ -f "$SRCROOT/.firebaserc" ]]; then
        production_ids+=$'\n'"$(sed -n 's/.*"production"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$SRCROOT/.firebaserc")"
    fi
    # The unedited placeholders of .firebaserc.example do not identify a project.
    production_ids="$(grep -v '^replace-with-' <<<"$production_ids" || true)"
    # Without a production project ID to compare against, the file cannot be trusted.
    if [[ -z "${production_ids//$'\n'/}" ]]; then
        echo "error: cannot verify $source_plist. Add the production alias to .firebaserc." >&2
        exit 1
    fi
    if grep -qxF "$project_id" <<<"$production_ids"; then
        echo "error: the $environment configuration points at the production project." >&2
        exit 1
    fi
fi

mkdir -p "$(dirname "$destination")"
cp "$source_plist" "$destination"

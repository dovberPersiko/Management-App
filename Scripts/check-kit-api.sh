#!/bin/sh
# Fails when the API that client apps use breaks against the git ref given. A break that is
# meant is listed in the allowlist, where the review sees it.
# A script of its own, because the Swift image that CI uses has no make.
set -eu
cd "$(dirname "$0")/.."
exec swift package diagnose-api-breaking-changes "${1:?usage: check-kit-api.sh <git ref>}" \
    --products DedicationsKit DedicationsDomain \
    --breakage-allowlist-path Scripts/kit-api-breakage-allowlist.txt

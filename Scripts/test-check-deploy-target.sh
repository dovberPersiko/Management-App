#!/bin/bash
# Tests Scripts/check-deploy-target.sh.
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/check-deploy-target.sh"
failures=0

# usage: expect <status> <description> <staging id> <production id>
expect() {
    STAGING_PROJECT_ID="$3" PRODUCTION_PROJECT_ID="$4" bash "$script" >/dev/null 2>&1
    local status=$?
    if [[ $status -eq $1 ]]; then echo "ok - $2"; else
        echo "not ok - $2 (exit $status)"
        failures=$((failures + 1))
    fi
}

expect 0 "a staging project is accepted" dedications-staging dedications-production
expect 0 "production may be unknown" dedications-staging-1a2b ""
expect 1 "a missing project is refused" "" dedications-production
expect 1 "the demo project is refused" demo-dedications-staging ""
expect 1 "a production project is refused" dedications-production ""
expect 1 "the production ID is refused even when it says staging" my-staging-app my-staging-app
expect 1 "extra arguments cannot hide in the ID" "dedications-staging --force" ""

((failures == 0))

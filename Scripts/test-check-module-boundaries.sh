#!/bin/bash
# Tests Scripts/check-module-boundaries.sh with throwaway fixtures.
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/check-module-boundaries.sh"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
failures=0

# usage: expect <status> <description> <directory> <source line>
expect() {
    rm -rf "${root:?}"/*
    mkdir -p "$root/Sources/DedicationsDomain" "$root/Sources/DedicationsKit" "$root/$3"
    printf '%s\n' "$4" >"$root/$3/Fixture.swift"
    bash "$script" "$root" >/dev/null 2>&1
    local status=$?
    if [[ $status -eq $1 ]]; then echo "ok - $2"; else
        echo "not ok - $2 (exit $status)"
        failures=$((failures + 1))
    fi
}

app=Apps/DedicationsAdmin/Sources

expect 0 "Domain may import Foundation" Sources/DedicationsDomain "import Foundation"
expect 1 "Domain may not import Firebase" Sources/DedicationsDomain "import FirebaseFirestore"
expect 1 "DedicationsKit may not import Firebase" Sources/DedicationsKit "@preconcurrency import FirebaseAuth"
expect 1 "an access level does not hide an import" Sources/DedicationsDomain "public import FirebaseCore"
expect 1 "a scoped import is checked" Sources/DedicationsKit "import class FirebaseFirestore.Firestore"
expect 1 "a second statement on a line is checked" Sources/DedicationsDomain "import Foundation; import SwiftUI"
expect 0 "a commented import is ignored" Sources/DedicationsDomain "// import FirebaseCore"
expect 0 "Data may import Firebase" Packages/DedicationsFirebase/Sources/DedicationsData "@preconcurrency import FirebaseFirestore"
expect 1 "admin screens may not import Data" $app/Presentation "import DedicationsData"
expect 0 "the composition root may import Data" $app/Application "import DedicationsData"
expect 1 "a new module needs a rule" Sources/DedicationsNew "import Foundation"

# usage: expect_manifest <status> <description> <line of the root Package.swift>
expect_manifest() {
    rm -rf "${root:?}"/*
    mkdir -p "$root/Sources/DedicationsDomain" "$root/Sources/DedicationsKit"
    printf '%s\n' "$3" >"$root/Package.swift"
    bash "$script" "$root" >/dev/null 2>&1
    local status=$?
    if [[ $status -eq $1 ]]; then echo "ok - $2"; else
        echo "not ok - $2 (exit $status)"
        failures=$((failures + 1))
    fi
}

expect_manifest 1 "the root package may not depend on another package" '    .package(url: "https://example.com/a.git", exact: "1.0.0")'
expect_manifest 0 "a commented dependency is ignored" '// .package(path: "x")'

rm -rf "${root:?}"/*
if bash "$script" "$root" >/dev/null 2>&1; then
    echo "not ok - an empty tree is rejected"
    failures=$((failures + 1))
else
    echo "ok - an empty tree is rejected"
fi

exit $((failures > 0))

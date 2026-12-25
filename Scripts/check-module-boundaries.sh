#!/bin/bash
# Fails when a module imports something Docs/ARCHITECTURE.md does not allow it to.
# Usage: check-module-boundaries.sh [repository root]
set -uo pipefail

root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
violations=0

# The modules each source directory may import.
allowed_imports() {
    case "$1" in
    Sources/DedicationsDomain) echo "Foundation" ;;
    Packages/DedicationsFirebase/Sources/DedicationsData)
        echo "Foundation DedicationsDomain FirebaseAuth FirebaseCore FirebaseFirestore"
        ;;
    Sources/DedicationsKit)
        echo "Foundation FoundationNetworking Observation SwiftUI UIKit DedicationsDomain"
        ;;
    Sources/DedicationsAdminPresentation) echo "Foundation Observation DedicationsDomain" ;;
    Sources/DedicationsTestSupport) echo "Foundation DedicationsDomain" ;;
    Sources/DedicationsRepositoryContracts) echo "Foundation Testing DedicationsDomain" ;;
    Apps/DedicationsAdmin/Sources/Application)
        echo "Foundation SwiftUI DedicationsAdminPresentation DedicationsData DedicationsDomain"
        ;;
    Apps/DedicationsAdmin/Sources/Presentation | Apps/DedicationsAdmin/Sources/PreviewSupport)
        echo "Foundation SwiftUI CoreGraphics DedicationsAdminPresentation DedicationsDomain \
DedicationsKit"
        ;;
    *) return 1 ;;
    esac
}

# Prints the module of every import statement in a Swift file, including attributed,
# access-level and scoped forms such as `@preconcurrency public import struct Foo.Bar`.
imported_modules() {
    tr ';' '\n' <"$1" | sed -nE \
        's/^[[:space:]]*(@[A-Za-z_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|private|fileprivate)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func|actor)[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*).*/\7/p'
}

check_directory() {
    local directory="$1" allowed file module
    if ! allowed="$(allowed_imports "$directory")"; then
        echo "error: $directory has no import rule. Add one to $(basename "$0")."
        violations=$((violations + 1))
        return
    fi
    while IFS= read -r file; do
        for module in $(imported_modules "$file"); do
            if [[ " $allowed " != *" $module "* ]]; then
                echo "error: ${file#"$root"/} imports $module, which $directory may not."
                violations=$((violations + 1))
            fi
        done
    done < <(find "$root/$directory" -name '*.swift')
}

for path in "$root"/Sources/*/ "$root"/Packages/*/Sources/*/ "$root"/Apps/DedicationsAdmin/Sources/*/; do
    [[ -d "$path" ]] || continue
    directory="${path#"$root"/}"
    check_directory "${directory%/}"
done

# Consumer apps download every dependency the root package declares, even ones DedicationsKit
# does not use, so external packages belong in a package under Packages/.
if [[ -f "$root/Package.swift" ]] && grep -v '^[[:space:]]*//' "$root/Package.swift" | grep -q '\.package('; then
    echo "error: the root Package.swift declares a package dependency."
    violations=$((violations + 1))
fi

# A root with no sources would otherwise pass without checking anything.
if [[ ! -d "$root/Sources/DedicationsDomain" || ! -d "$root/Sources/DedicationsKit" ]]; then
    echo "error: DedicationsDomain or DedicationsKit is missing under $root/Sources."
    violations=$((violations + 1))
fi

if ((violations > 0)); then
    exit 1
fi
echo "Module boundaries are respected."

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

fail() {
    echo "License verification failed: $*" >&2
    exit 1
}

REQUIRED_FILES=(
    "LICENSE"
    "LICENSES/README.md"
    "LICENSES/GPL-3.0-or-later.txt"
    "LICENSES/GPL-2.0.txt"
    "LICENSES/LGPL-2.1-or-later.txt"
    "LICENSES/MIT-emu2413.txt"
    "LICENSES/MIT-psflib.txt"
    "LICENSES/MIT-OpenBIOS.txt"
    "LICENSES/Apache-2.0.txt"
    "LICENSES/Apache-2.0-with-Swift-Runtime-Library-Exception.txt"
    "LICENSES/swift-log-NOTICE.txt"
    "LICENSES/MIT-ZIPFoundation.txt"
    "THIRD_PARTY_NOTICES.md"
    "THIRD_PARTY_UPDATES.md"
    "Packages/OpenPSF/LICENSES/GPL-3.0-or-later.txt"
    "Packages/OpenPSF/LICENSES/MIT-psflib.txt"
    "Packages/OpenPSF/LICENSES/MIT-OpenBIOS.txt"
    "Packages/Libgme/LICENSES/LGPL-2.1-or-later.txt"
    "Packages/Libgme/LICENSES/GPL-2.0.txt"
    "Packages/Libgme/LICENSES/MIT-emu2413.txt"
)

for file in "${REQUIRED_FILES[@]}"; do
    [[ -s "$file" ]] || fail "missing or empty required file: $file"
done

cmp -s "LICENSE" "LICENSES/GPL-3.0-or-later.txt" \
    || fail "root LICENSE differs from LICENSES/GPL-3.0-or-later.txt"

cmp -s "LICENSES/GPL-3.0-or-later.txt" "Packages/OpenPSF/LICENSES/GPL-3.0-or-later.txt" \
    || fail "OpenPSF GPL-3.0-or-later license differs from canonical copy"
cmp -s "LICENSES/MIT-psflib.txt" "Packages/OpenPSF/LICENSES/MIT-psflib.txt" \
    || fail "OpenPSF psflib license differs from canonical copy"
cmp -s "LICENSES/MIT-OpenBIOS.txt" "Packages/OpenPSF/LICENSES/MIT-OpenBIOS.txt" \
    || fail "OpenPSF OpenBIOS license differs from canonical copy"
cmp -s "LICENSES/LGPL-2.1-or-later.txt" "Packages/Libgme/LICENSES/LGPL-2.1-or-later.txt" \
    || fail "Libgme LGPL-2.1-or-later license differs from canonical copy"
cmp -s "LICENSES/GPL-2.0.txt" "Packages/Libgme/LICENSES/GPL-2.0.txt" \
    || fail "Libgme GPL-2.0 license differs from canonical copy"
cmp -s "LICENSES/MIT-emu2413.txt" "Packages/Libgme/LICENSES/MIT-emu2413.txt" \
    || fail "Libgme emu2413 license differs from canonical copy"

APP_LICENSE_DIR="Sources/MusicPlayeriOS/DisclaimerScreen/Licenses"
APP_LICENSE_PAIRS=(
    "LICENSES/GPL-3.0-or-later.txt:gpl-3.0.txt"
    "LICENSES/LGPL-2.1-or-later.txt:lgpl-2.1.txt"
    "LICENSES/MIT-emu2413.txt:mit-emu2413.txt"
    "LICENSES/MIT-psflib.txt:mit-psflib.txt"
    "LICENSES/MIT-OpenBIOS.txt:mit-openbios.txt"
    "LICENSES/Apache-2.0-with-Swift-Runtime-Library-Exception.txt:apache-2.0-swift-atomics.txt"
    "LICENSES/MIT-ZIPFoundation.txt:mit-zipfoundation.txt"
)

for pair in "${APP_LICENSE_PAIRS[@]}"; do
    src="${pair%%:*}"
    dst="$APP_LICENSE_DIR/${pair##*:}"
    [[ -s "$dst" ]] || fail "missing app license resource: $dst"
    cmp -s "$src" "$dst" || fail "app license resource differs from canonical copy: $dst"
done

SWIFT_LOG_APP="$APP_LICENSE_DIR/apache-2.0-swift-log.txt"
[[ -s "$SWIFT_LOG_APP" ]] || fail "missing app license resource: $SWIFT_LOG_APP"
grep -q "Apache License" "$SWIFT_LOG_APP" || fail "swift-log license text incomplete"
grep -q "The SwiftLog Project" "$SWIFT_LOG_APP" || fail "swift-log NOTICE attribution missing"
grep -q "SwiftNIO" "$SWIFT_LOG_APP" || fail "swift-log SwiftNIO attribution missing"

EXPECTED_APP_LICENSE_FILES=$'apache-2.0-swift-atomics.txt\napache-2.0-swift-log.txt\ngpl-3.0.txt\nlgpl-2.1.txt\nmit-emu2413.txt\nmit-openbios.txt\nmit-psflib.txt\nmit-zipfoundation.txt'
ACTUAL_APP_LICENSE_FILES="$(cd "$APP_LICENSE_DIR" && printf '%s\n' *.txt | sort)"
[[ "$ACTUAL_APP_LICENSE_FILES" == "$EXPECTED_APP_LICENSE_FILES" ]] \
    || fail "unexpected set of app license resources in $APP_LICENSE_DIR"

while IFS= read -r name; do
    [[ -s "$APP_LICENSE_DIR/$name.txt" ]] || fail "DisclaimerContent references missing license resource: $name.txt"
done < <(sed -n 's/.*loadLicenseText(named: "\([^"]*\)").*/\1/p' "Sources/MusicPlayeriOS/DisclaimerScreen/DisclaimerContent.swift")

for component in "libgme" "OpenPSF" "psflib" "OpenBIOS" "swift-log" "swift-atomics" "ZIPFoundation"; do
    grep -q "$component" "THIRD_PARTY_NOTICES.md" || fail "THIRD_PARTY_NOTICES.md missing component: $component"
done

echo "License and notice verification passed."

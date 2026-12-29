#!/usr/bin/env bash
set -euo pipefail

SIMULATOR_ID="$(
    xcrun simctl list devices available -j | python3 -c '
import json
import sys

devices = [
    device
    for items in json.load(sys.stdin).get("devices", {}).values()
    for device in items
    if device.get("isAvailable", True)
]
for target in ("iPhone 17 Pro", "iPhone 17"):
    for device in devices:
        if device.get("name") == target:
            print(device["udid"])
            raise SystemExit(0)
for device in devices:
    if device.get("name", "").startswith("iPhone"):
        print(device["udid"])
        raise SystemExit(0)
raise SystemExit(1)
' 2>/dev/null || true
)"

if [[ -z "$SIMULATOR_ID" ]]; then
    RUNTIME_ID="$(
        xcrun simctl list runtimes available -j | python3 -c '
import json
import sys

runtimes = [
    runtime
    for runtime in json.load(sys.stdin).get("runtimes", [])
    if runtime.get("platform") == "iOS" and runtime.get("isAvailable", True)
]
print(runtimes[0]["identifier"] if runtimes else "")
'
    )"
    DEVICE_TYPE_ID="$(
        xcrun simctl list devicetypes -j | python3 -c '
import json
import sys

device_types = json.load(sys.stdin).get("devicetypes", [])
for target in ("iPhone 17 Pro", "iPhone 17"):
    for device_type in device_types:
        if device_type.get("name") == target:
            print(device_type["identifier"])
            raise SystemExit(0)
for device_type in device_types:
    if device_type.get("name", "").startswith("iPhone"):
        print(device_type["identifier"])
        raise SystemExit(0)
raise SystemExit(1)
'
    )"

    if [[ -z "$RUNTIME_ID" || -z "$DEVICE_TYPE_ID" ]]; then
        echo "No available iOS simulator runtime or iPhone device type found." >&2
        exit 1
    fi

    SIMULATOR_ID="$(xcrun simctl create "Materiii CI" "$DEVICE_TYPE_ID" "$RUNTIME_ID")"
fi

printf '%s\n' "$SIMULATOR_ID"

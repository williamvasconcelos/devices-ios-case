#!/bin/bash
# Prints the UDID of an iPhone 17 Pro on the newest installed iOS 26 runtime: the model and iOS major version the
# snapshot references were recorded with (README → Testes de snapshot).
set -euo pipefail

xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
runtimes = sorted((r for r in devices if "iOS-26" in r), reverse=True)
print(next(d["udid"] for r in runtimes for d in devices[r] if d["name"] == "iPhone 17 Pro"))
'

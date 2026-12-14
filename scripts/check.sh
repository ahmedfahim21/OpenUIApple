#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --force-resolved-versions -c release -Xswiftc -warnings-as-errors
swift test --force-resolved-versions
products=$(swift build --show-bin-path)
guide=.build/GuideExamples.swift
# Compile the linked controller, SwiftUI host and PDF examples together.
awk '
  /^## Render your first answer$/ { section=1 }
  /^## Connect a backend$/ { section=0 }
  /^## Register a calculation$/ { section=1 }
  /^## Try the same answer in another destination$/ { section=0 }
  /^```swift$/ && section { code=1; count++; next }
  /^```$/ { code=0 }
  code { print }
  END { if (count < 6) exit 1 }
' Sources/OpenUIApple/OpenUIApple.docc/GettingStarted.md > "$guide"
swiftc -typecheck -warnings-as-errors -swift-version 6 -I "$products" "$guide"
git diff --exit-code -- Package.resolved

# Keep the README quick start identical to the compiled DocC example.
extractController() {
    awk '/^import AppKit$/ { copy=1 } /^```$/ && copy { exit } copy { print }' "$1"
}
diff -u <(extractController README.md) <(extractController "$guide" | sed '/^import SwiftUI$/,$d')

# Use the same optimized renderer and latency budgets on developer Macs and CI.
OPENUI_BENCH=1 swift test --force-resolved-versions -c release --filter StreamingTests

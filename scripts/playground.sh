#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Swift Build can pass the deployment target as both versions to ld. AppKit
# checks the linked SDK when choosing the system appearance. Keep the minimum
# in sync with Package.swift and use the active Xcode SDK for the second value.
sdk=$(xcrun --sdk macosx --show-sdk-version)
exec swift run -Xlinker -platform_version -Xlinker macos -Xlinker 14.0 -Xlinker "$sdk" Playground "$@"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
checkExtension() {
    local sdk="$1" target="$2"
    echo "Checking $target"
    xcrun swiftc -application-extension -warnings-as-errors -typecheck -sdk "$(xcrun --sdk "$sdk" --show-sdk-path)" \
        -target "$target" Sources/OpenUIAppleWidgets/*.swift
}
checkExtension macosx arm64-apple-macos14
checkExtension iphonesimulator arm64-apple-ios17.0-simulator
checkExtension watchsimulator arm64-apple-watchos10.0-simulator
checkExtension xrsimulator arm64-apple-xros26.0-simulator

# Compile both sides against the same extension-safe module.
mkdir -p .build
modules=$(mktemp -d .build/widgets.XXXXXX)
ios=(-sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios17.0-simulator -parse-as-library)
xcrun swiftc "${ios[@]}" -application-extension -emit-module -module-name OpenUIAppleWidgets \
    Sources/OpenUIAppleWidgets/*.swift -emit-module-path "$modules/OpenUIAppleWidgets.swiftmodule"
xcrun swiftc "${ios[@]}" -I "$modules" -typecheck Examples/Delivery/Demo.swift
xcrun swiftc "${ios[@]}" -I "$modules" -typecheck -application-extension Examples/Delivery/Extension.swift
watch=(-sdk "$(xcrun --sdk watchsimulator --show-sdk-path)" -target arm64-apple-watchos10.0-simulator -parse-as-library)
mkdir -p "$modules/watch"
xcrun swiftc "${watch[@]}" -application-extension -emit-module -module-name OpenUIAppleWidgets \
    Sources/OpenUIAppleWidgets/*.swift -emit-module-path "$modules/watch/OpenUIAppleWidgets.swiftmodule"
xcrun swiftc "${watch[@]}" -I "$modules/watch" -typecheck Examples/Watch/Listening.swift

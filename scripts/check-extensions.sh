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

# Compile the phone host with its shortcuts. Run both intent handlers against
# a local fixture using the same App Intents API on macOS.
xcrun swiftc "${ios[@]}" -I "$modules" -typecheck Examples/Simulator/{Preview,Shortcuts}.swift
mkdir -p "$modules/mac"
xcrun swiftc -parse-as-library -whole-module-optimization -emit-module -emit-object \
    -module-name OpenUIAppleWidgets Sources/OpenUIAppleWidgets/*.swift \
    -emit-module-path "$modules/mac/OpenUIAppleWidgets.swiftmodule" -o "$modules/mac/Widgets.o"
awk '/^### Build a widget snapshot$/ {section=1} section && /^```swift/ {code=1; next} code && /^```/ {exit} code' \
    Sources/OpenUIApple/OpenUIApple.docc/GettingStarted.md > "$modules/mac/Snapshot.swift"
test -s "$modules/mac/Snapshot.swift"
xcrun swiftc -warnings-as-errors -I "$modules/mac" -typecheck "$modules/mac/Snapshot.swift"
cat > "$modules/mac/Verify.swift" <<'SWIFT'
import AppIntents
import Foundation
import OpenUIAppleWidgets

@main
struct Verify {
    static func main() async throws {
        let file = Bundle.main.bundleURL.appendingPathComponent("Widget.json")
        let fixture = #"{"date":0,"title":"Van 2","primary":{"label":"Next stop","value":"Bookshop Mitte"},"secondary":{"label":"Stops done","value":"1 of 4"}}"#
        try Data(fixture.utf8).write(to: file)
        let summary = try await ReadSavedAnswer().perform()
        let primary = try await GetPrimaryMetric().perform()
        precondition(summary.value == "Van 2. Next stop: Bookshop Mitte. Stops done: 1 of 4")
        precondition(primary.value == "Bookshop Mitte")
        let quote = AnswerEntry(date: .now, title: "Print", primary: .init(label: "Quote", value: "$63"))
        try JSONEncoder().encode(quote).write(to: file)
        let updated = try await ReadSavedAnswer().perform()
        let cost = try await GetPrimaryMetric().perform()
        precondition(updated.value == "Print. Quote: $63" && cost.value == "$63")
        try Data("{}".utf8).write(to: file)
        do {
            _ = try await GetPrimaryMetric().perform()
            preconditionFailure("Malformed snapshots must fail")
        } catch DecodingError.keyNotFound { print("Verified both App Intents and malformed input") }
    }
}
SWIFT
xcrun swiftc -parse-as-library -I "$modules/mac" Examples/Simulator/Shortcuts.swift \
    "$modules/mac/Verify.swift" "$modules/mac/Widgets.o" -o "$modules/mac/Verify"
"$modules/mac/Verify"

#!/bin/bash
# Invoked by Playground with a selected CoreSimulator UUID and private snapshot directory.
set -euo pipefail
cd "$(dirname "$0")/.."
device=$1
platform=$2
work=$3
[[ $device =~ ^[0-9a-fA-F-]{36}$ && -f "$work/Widget.json" ]] || exit 64
case "$platform" in
    watchOS) sdk=watchsimulator; target=watchos10.0; minimum=10.0; supported=WatchSimulator; family=4 ;;
    iOS) sdk=iphonesimulator; target=ios17.0; minimum=17.0; supported=iPhoneSimulator; family=1 ;;
    *) exit 64 ;;
esac
app="$work/Preview.app"
identifier=com.ahmedfahim.openuiapple.preview
mkdir "$app"
cp "$work/Widget.json" "$app/"
args=(-parse-as-library -sdk "$(xcrun --sdk "$sdk" --show-sdk-path)" -target "$(uname -m)-apple-$target-simulator" -I "$work")
compile() { xcrun --sdk "$sdk" swiftc "${args[@]}" "$@"; }
manifest() {
    local plist="$1/Info.plist"
    plutil -create xml1 "$plist"
    plutil -insert CFBundleExecutable -string "$2" "$plist"
    plutil -insert CFBundleName -string "OpenUI Preview" "$plist"
    plutil -insert CFBundleIdentifier -string "$3" "$plist"
    plutil -insert CFBundlePackageType -string "$4" "$plist"
    plutil -insert CFBundleVersion -string 1 "$plist"
    plutil -insert CFBundleShortVersionString -string 1.0 "$plist"
    plutil -insert MinimumOSVersion -string "$minimum" "$plist"
    plutil -insert CFBundleSupportedPlatforms -json "[\"$supported\"]" "$plist"
    plutil -insert UIDeviceFamily -json "[$family]" "$plist"
}
compile -application-extension -emit-module -emit-object -module-name OpenUIAppleWidgets \
    Sources/OpenUIAppleWidgets/AnswerWidget.swift -emit-module-path "$work/OpenUIAppleWidgets.swiftmodule" -o "$work/Entry.o"
manifest "$app" Preview "$identifier" APPL
if [[ $platform == watchOS ]]; then
    plutil -insert WKApplication -bool YES "$app/Info.plist"
    plutil -insert WKWatchOnly -bool YES "$app/Info.plist"
    compile Examples/Watch/Listening.swift "$work/Entry.o" -o "$app/Preview"
else
    ext="$app/PlugIns/Widgets.appex"
    mkdir -p "$ext"
    manifest "$ext" Widgets "$identifier.widgets" 'XPC!'
    for bundle in "$app" "$ext"; do
        plutil -replace UIDeviceFamily -json '[1,2]' "$bundle/Info.plist"
        plutil -insert DTPlatformName -string "$sdk" "$bundle/Info.plist"
        plutil -insert DTSDKName -string "$sdk$(xcrun --sdk "$sdk" --show-sdk-version)" "$bundle/Info.plist"
    done
    plutil -insert UILaunchScreen -dictionary "$app/Info.plist"
    plutil -insert NSSupportsLiveActivities -bool YES "$app/Info.plist"
    plutil -insert NSExtension -json '{"NSExtensionPointIdentifier":"com.apple.widgetkit-extension"}' "$ext/Info.plist"
    cp "$work/Widget.json" "$ext/"
    if [[ -f "$work/Activity.json" ]]; then cp "$work/Activity.json" "$app/"; fi
    compile Examples/Simulator/Preview.swift "$work/Entry.o" -o "$app/Preview"
    compile -D WIDGET_EXTENSION -application-extension -Xlinker -e -Xlinker _NSExtensionMain \
        Examples/Simulator/Preview.swift "$work/Entry.o" -o "$ext/Widgets"
    codesign -f -s - "$ext"
fi
codesign -f -s - "$app"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
xcrun simctl launch --terminate-running-process "$device" "$identifier"

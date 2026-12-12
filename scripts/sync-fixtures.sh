#!/bin/bash
# Copy the OpenUI Lang 1.0 conformance fixtures from the pinned openui checkout into the test bundle.
# Run after changing the openui version in Package.swift, then run `swift test`.
set -euo pipefail
cd "$(dirname "$0")/.."

swift package resolve --force-resolved-versions >/dev/null
source=.build/checkouts/openui
target=Tests/OpenUIAppleTests/Fixtures/openui-1.0
rm -rf "$target"
mkdir -p "$target"
cp -R "$source/spec/fixtures/1.0/." "$target/"
cp "$source/LICENSE" "$target/LICENSE"
revision=$(git -C "$source" rev-parse HEAD)
printf 'Copied from https://github.com/thesysdev/openui/tree/%s/spec/fixtures/1.0 by scripts/sync-fixtures.sh.\n' "$revision" > "$target/SOURCE"
echo "Synced $(find "$target" -name expected.json | wc -l | tr -d ' ') cases from $revision"

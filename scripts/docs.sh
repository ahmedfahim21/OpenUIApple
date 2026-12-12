#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
catalog=Sources/OpenUIApple/OpenUIApple.docc
swift run Playground --examples
cp .build/gallery/example-{0,1,2,3,4,6,7}.png "$catalog/Resources/"
node --experimental-strip-types scripts/guides.mts
swift package dump-symbol-graph --skip-synthesized-members
mkdir -p .build/graphs
cp .build/out/symbolgraph/OpenUIApple.symbols.json .build/graphs/
xcrun docc convert Sources/OpenUIApple/OpenUIApple.docc --additional-symbol-graph-dir .build/graphs --output-dir .build/site --hosting-base-path OpenUIApple --transform-for-static-hosting --warnings-as-errors --fallback-bundle-identifier com.ahmedfahim.OpenUIApple
node --experimental-strip-types scripts/site.mts
if [ -d docs ]; then mv docs "$(mktemp -d .build/previous.XXXXXX)/docs"; fi
mv .build/site docs

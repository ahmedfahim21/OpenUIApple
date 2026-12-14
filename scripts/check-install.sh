#!/bin/bash
# Build a separate client from the README's version rule. Pass a local repository
# URL to exercise a release candidate before publishing it.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
client=$(mktemp -d "$PWD/.build/consumer.XXXXXX")
mkdir -p "$client/Sources/Verify"
url=${1:-https://github.com/ahmedfahim21/OpenUIApple.git}
version=$(awk -F'"' '/^\.package\(url: .*from: / {print $4; exit}' README.md)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
cat > "$client/Package.swift" <<SWIFT
// swift-tools-version: 6.4
import PackageDescription
let package = Package(
    name: "Consumer",
    platforms: [.macOS(.v14)],
    dependencies: [.package(url: "$url", from: "$version")],
    targets: [.executableTarget(name: "Verify", dependencies: [
        .product(name: "OpenUIApple", package: "OpenUIApple"),
        .product(name: "OpenUIAppleWidgets", package: "OpenUIApple")
    ])]
)
SWIFT
cat > "$client/Sources/Verify/Verify.swift" <<'SWIFT'
import AppKit
import OpenUIApple
import OpenUIAppleWidgets

@main struct Verify {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        let document = try AppleDocument()
        let view = AnswerView()
        document.onChange = { [weak document] in
            if let document { view.display(document) }
        }
        document.push(#"root = Column([Metric("Parcels", "#)
        document.push(#"12), Metric("Stops", 4)])"#)
        document.finish()
        precondition(document.errors.isEmpty && document.nodes.count == 2)
        let snapshot = try document.widgetEntry(title: "Route", primary: "Stops", secondary: "Parcels")
        precondition(snapshot.primary == .init(label: "Stops", value: "4"))
        precondition(snapshot.secondary == .init(label: "Parcels", value: "12"))
        let entry = AnswerEntry(date: snapshot.date, title: snapshot.title,
                                primary: snapshot.primary, secondary: snapshot.secondary,
                                visual: .progress(current: 4, total: 6))
        let decoded = try JSONDecoder().decode(AnswerEntry.self, from: JSONEncoder().encode(entry))
        precondition(decoded == entry)
        _ = AnswerWidgetView(decoded)
        let pdf = try AnswerPDF(document.pdf(), filename: "Route.pdf")
        precondition(pdf.data.starts(with: Data("%PDF-".utf8)))
        document.reset()
        document.push(#"$guests = 37"# + "\n")
        document.push(#"root = Column([Metric("Tables", @Ceil($guests / 6)), Diagram("Room", [["text","ink",20,50,"Workshop"]])])"#)
        document.finish()
        precondition(document.errors.isEmpty)
        let saved = try document.storedMessage(fields: ["$guests"])
        let restored = try AppleDocument()
        try restored.restore(StoredAnswer(reading: saved.encoded))
        let plan = try restored.widgetEntry(title: "Workshop", primary: "Tables")
        precondition(plan.primary == .init(label: "Tables", value: "7"))
        let printable = try restored.pdf()
        precondition(printable.string?.contains("Workshop") == true)
        print("Consumer verified AppKit, widgets, calculations, restored state and vector PDF output")
    }
}
SWIFT
swift run --package-path "$client" Verify
echo "Resolved package versions in $client/Package.resolved"

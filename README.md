<p align="center">
  <img src="Sources/Playground/openui-apple.svg" width="96" height="96" alt="">
</p>

<h1 align="center">OpenUI Apple</h1>

<p align="center">Render streaming OpenUI Lang as native AppKit controls.<br>Turn the same answer into an editable PDF, a widget or a Live Activity.</p>

<p align="center">
  <a href="https://github.com/ahmedfahim21/OpenUIApple/releases/tag/1.1.0"><img src="https://img.shields.io/badge/release-1.1.0-1671e8" alt="Release 1.1.0"></a>
  <img src="https://img.shields.io/badge/Swift-6.4%2B-F05138" alt="Swift 6.4 or later">
  <img src="https://img.shields.io/badge/SwiftPM-compatible-248a3d" alt="Swift Package Manager">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-666666" alt="MIT license"></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/AppKit-macOS%2014%2B-007AFF" alt="AppKit renderer for macOS 14 or later">
  <img src="https://img.shields.io/badge/WidgetKit-macOS%2014%2B-5856D6" alt="Widgets for macOS 14 or later">
  <img src="https://img.shields.io/badge/WidgetKit-iOS%20%26%20iPadOS%2017%2B-5856D6" alt="Widgets for iOS and iPadOS 17 or later">
  <img src="https://img.shields.io/badge/WidgetKit-watchOS%2010%2B-5856D6" alt="Widgets for watchOS 10 or later">
  <img src="https://img.shields.io/badge/WidgetKit-visionOS%2026%2B-5856D6" alt="Widgets for visionOS 26 or later">
</p>

## Preview

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices~dark.png">
  <img width="100%" src="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices.png" alt="A podcast dashboard on Mac and its widget and Watch snapshots showing 12,480 listeners and 4,286 downloads.">
</picture>

A podcast producer asks how the show did this week. Your Mac app renders the chart and period selector as the answer arrives. Choose two metrics for a widget or Watch app. Your app controls when to share them.

[Watch the renderer](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Watch-the-renderer) · [Browse 55 components](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) · [Explore 35 examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/)

## Install

In Xcode 27, choose File → Add Package Dependencies and enter `https://github.com/ahmedfahim21/OpenUIApple.git`. Select Up to Next Major Version from `1.1.0`. In `Package.swift`, use Swift 6.4 or later and add this dependency.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", from: "1.1.0")
```

Link the product your target needs.

| Product | Platforms | Use it for |
| --- | --- | --- |
| `OpenUIApple` | macOS 14+ | AppKit controls, SwiftUI hosting, PDF forms, maps and streaming |
| `OpenUIAppleWidgets` | macOS 14+, iOS 17+, iPadOS 17+, watchOS 10+, visionOS 26+ | Widget snapshots and iPhone Live Activities |

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

## Usage

Keep one document per answer. Call `push` for each chunk and `finish` when the stream ends. Set `AnswerController()` as your window’s content view controller to try this local example.

```swift
import AppKit
import OpenUIApple

@MainActor
final class AnswerController: NSViewController {
    private let answer = AnswerView()
    private var document: AppleDocument?

    override func loadView() { view = answer }

    override func viewDidLoad() {
        super.viewDidLoad()
        do {
            let model = try AppleDocument()
            document = model
            model.onChange = { [weak self, weak model] in
                guard let self, let model else { return }
                self.answer.display(model)
            }
            model.push("root = Card([title, task])\n")
            model.push("title = Heading(\"Before you leave\")\n")
            model.push("task = Checkbox(\"Pack charger\", false)")
            model.finish()
            for error in model.errors { NSLog("%@", error) }
        } catch { NSApp.presentError(error) }
    }
}
```

Keep the same view mounted when the model revises an answer. `applyPatch(_:)` updates the affected controls while preserving unrelated edits and focus.

## Examples

The Mac playground is an optional sample host. Saved examples run without a model key. Try Workshop plan to edit a guest count in a PDF and watch the seating diagram and order total change.

```sh
git clone --branch 1.1.0 https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
./scripts/playground.sh
```

In Print break-even, press ⌘R and type 18 while the quote streams. The supplier lowers the setup fee. The quote drops from $78 to $63 and your quantity stays put.

Press ⌘F to find examples by component. Option-click a control to inspect its binding, native class and current value. Press ⌘I to toggle the inspector.

## Documentation

- [Embed a renderer in AppKit or SwiftUI](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/)
- [Stream from a model](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Stream-from-a-model)
- [Edit a PDF and update its source](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Review-changes-in-PDFKit)
- [Build a widget from an answer](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Choose-a-widget-layout)
- [Use Shortcuts on iPhone](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Use-an-answer-in-Shortcuts)
- [Documentation for coding assistants](https://ahmedfahim21.github.io/OpenUIApple/llms.txt)

## Verify

Run `bash scripts/check.sh` to build, test and type-check the examples. The OpenUI Lang 1.0 suite covers 59 program fixtures and 12 interaction fixtures. Run `bash scripts/check-extensions.sh` to check the widget library against each platform SDK.

[Release notes](https://github.com/ahmedfahim21/OpenUIApple/releases/tag/1.1.0) · [MIT license](LICENSE) · [Image credits](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Exhibit-cover) · [Ahmed Fahim](https://ahmedfahim.dev/) · [GitHub](https://github.com/ahmedfahim21)

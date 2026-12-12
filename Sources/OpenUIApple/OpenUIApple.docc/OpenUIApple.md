# ``OpenUIApple``

Stream OpenUI Lang into native Mac controls, interactive maps and fillable PDF documents.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

Build a live answer from a stream of text. As the answer arrives, a person can adjust a slider or fill in a form without losing their changes.

@Image(source: "Studio.png", alt: "The Mac playground showing a music dashboard, source editor and live state inspector.")

## Install with Swift Package Manager

In Xcode, choose File → Add Package Dependencies, paste the repository URL and select version 0.2.0. Add the OpenUIApple product to your app target. Use macOS 14 or later and Swift 6.4 with Xcode 27.

```
https://github.com/ahmedfahim21/OpenUIApple.git
```

For a package, add the following entries to the dependencies of your package and target respectively.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", from: "0.2.0")
```

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

## Try it on your Mac

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
swift run Playground
```

Choose Studio metrics and switch from Week to Month. Drag the slider and watch the gauge update. Press Replay to stream the example again. Use the inspector button to hide the source and expand the preview.

The playground streams local example programs. No model key is required. Map tiles need an internet connection.

## Render your first answer

Keep a document and a view alive together. Forward each new text chunk to ``AppleDocument/push(_:)``, including newlines between statements. Call ``AppleDocument/finish()`` at the end.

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

For an asynchronous transport, pass decoded chunks to ``AppleDocument/consume(_:)``. Use ``AppleCatalog/prompt`` to describe supported components to your model. Keep credentials on your server.

## Connect a backend

Use the [component spec](https://ahmedfahim21.github.io/OpenUIApple/openui-spec.json) with the official TypeScript prompt generator, or use the [model prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) directly. Export ``AppleDocument/specJSON`` instead when you register custom components. Keep the order of the properties intact.

```typescript
import { readFileSync } from "node:fs";
import { generateSystemPrompt } from "@openuidev/lang-core";

const library = JSON.parse(readFileSync("openui-spec.json", "utf8"));
const systemPrompt = generateSystemPrompt({ library });
```

## Choose which actions to handle

Buttons can update the local store with `@Set` and `@Reset`. To request a follow-up or open a link, register a handler. Your app decides whether to act on the request. No link opens automatically. Use an allowlist before presenting URLs. Remote tool execution is unsupported.

```swift
let model = try AppleDocument(components: []) { event in
    switch event {
    case .continueConversation(let message, _):
        print("Review follow-up", message)
    case .openURL(let url):
        print("Review destination", url)
    }
}
```

## Topics

### Build an interface

- <doc:Examples>
- <doc:Components>
- <doc:Streaming>
- ``AppleCatalog``

### Extend the renderer

- ``NativeComponent``
- ``HostAction``
- ``AppleDocument/init(components:onAction:)``
- ``AppleDocument/specJSON``

### Render and export

- ``AppleDocument``
- ``AnswerView``
- ``AnswerMap``
- ``AppleDocument/pdf()``

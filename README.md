<img src="scripts/icons/openui-apple.svg" width="84" alt="OpenUI Apple logo">

# OpenUI Apple

A Swift package for rendering streamed OpenUI Lang in macOS apps. Bind AppKit controls, MapKit pins and editable PDFKit forms to one document.

[Developer guide](https://ahmedfahim21.github.io/OpenUIApple/) · [29 components](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) · [Eight examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/) · [MIT](LICENSE)

“What if we stay another night in Kyoto?” A model can return a budget with a stepper for nights and a switch for the rail pass. Change either and the total updates locally. Ask for a walking tour and the same integration can render the stops on a MapKit map. Your app chooses which tools the model can use.

## Install with Swift Package Manager

Requires macOS 14 or later and a Swift 6.4 toolchain. In Xcode 27 choose File → Add Package Dependencies, paste the URL and select the `main` branch. Link the `OpenUIApple` library to your target. The optional Playground executable stays separate.

```
https://github.com/ahmedfahim21/OpenUIApple.git
```

In `Package.swift`, add this to the package dependencies.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", branch: "main")
```

Add the library to your target dependencies and commit your app’s `Package.resolved` to keep builds reproducible.

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

## Render a streamed answer

Keep the controller alive in your window. The example uses three local chunks, so you can try it without a model or API key.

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

For a network stream, pass decoded text chunks to `document.consume(_:)`. The [guide](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/) shows how to embed this controller in SwiftUI, handle errors and register typed queries and mutations.

## Work with the same answer across views

- Keep edits while the rest of a form streams in. The library uses the official OpenUILang parser and evaluator.
- Show a document’s locations in `AnswerMap` without asking the model for another response.
- Create `let form = try document.makeForm()` and display `form.pdf` in PDFKit. Call `form.apply()` to validate edits and update dependent values together. Export an independent [fillable PDF](docs/registration.pdf) with `try document.pdf()`.

## Where it runs

The renderer targets macOS 14+. Export a fillable registration for iPad, present a changing budget on Apple TV over AirPlay or review a dashboard on Vision Pro with Mac Virtual Display. These use documents or a shared Mac display. A watchOS checklist needs a companion app. See the [device guide](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Where-the-answer-can-go).

## Optional Mac playground

The sample app lets you inspect source, state and diagnostics alongside the rendered result. It runs local examples. Map tiles require internet access.

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
swift run Playground
```

Choose Trip checklist and press Replay. Toggle a checkbox as the remaining components arrive. In Registration form, switch to PDFKit, edit a name and choose Apply Changes. The AppKit summary updates with the new name. Open Walking tour in MapKit to explore the stops. Map tiles need internet access.

![OpenUI Apple playground](Sources/OpenUIApple/OpenUIApple.docc/Resources/Studio.png)

## Use the docs with a coding agent

Choose Setup for agents on a [guide page](https://ahmedfahim21.github.io/OpenUIApple/) and paste the instructions into Claude Code, Codex or Cursor. Copy Markdown copies the current article. Open sends a question and the public page link to your chosen assistant. Browse the [text index](https://ahmedfahim21.github.io/OpenUIApple/llms.txt) for all pages.

## Verify

Run `bash scripts/check.sh` to build in release mode, test the renderer and type-check the guide against the locked dependencies. Run `swift test` for a shorter feedback loop. Run `swift run Playground --examples` on a Mac with a graphical session to replay every sample and regenerate the gallery in `.build/gallery`. Run `bash scripts/docs.sh` with Xcode 27 and Node 22.15+ to build the DocC site and assistant indexes.

---

Built by [Ahmed Fahim](https://ahmedfahim.dev/) · [@ahmedfahim21](https://github.com/ahmedfahim21) · [MIT license](LICENSE)

<img src="scripts/icons/openui-apple.svg" width="84" alt="OpenUI Apple logo">

# OpenUI Apple

A Swift package for rendering streamed OpenUI Lang in macOS apps. Bind AppKit controls, MapKit pins and editable PDFKit forms to one document.

[Developer guide](https://ahmedfahim21.github.io/OpenUIApple/) · [30 components](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) · [14 examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/) · [MIT](LICENSE)

“What if we stay another night in Kyoto?” A model can return a budget with a stepper for nights and a switch for the rail pass. Change either and the total updates locally. Ask for a walking tour and the same integration can render the stops on a MapKit map. Your app chooses which tools the model can use.

## Why AppKit, PDFKit and MapKit

OpenUI already renders in SwiftUI. This package targets the Mac frameworks those renderers leave out:

- AppKit: real `NSStackView`, `NSTableView`, `NSDatePicker` and grouped form rows, embeddable in any existing AppKit window or SwiftUI view.
- PDFKit: the same answer becomes a fillable PDF. Edit it in a `PDFView`, call `form.apply()` and the values flow back into the live document. An invoice or expense report prints as a ruled document with right-aligned amounts.
- MapKit: places and routes in an answer become pins and lines without another model call.

One `AppleDocument` drives all three, so an edit made in the PDF updates the AppKit totals and the map.

## Spec coverage

The test suite runs the OpenUI Lang 1.0 conformance fixtures through the real renderer: 58 of 59 program cases, and 12 of 12 interaction cases clicked and typed into AppKit controls. The remaining case fails in the reference Swift parser and is tracked as a known issue. Incremental edits (`applyPatch`), spec-shaped host events with form state, custom actions and validation rules are all supported.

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
- Apply a follow-up edit from the model with `document.applyPatch(_:)`. Values the person entered stay put.
- Handle buttons in your app. Each `HostAction` carries the request and the values of its form, and `event.json` is the event in the spec’s shape. Register a `CustomAction`, such as copying an invoice summary, to let the model call your code.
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

Choose a tab to browse its examples. Press Command-I to inspect the request and program or Command-R to replay the stream.

- AppKit lists all 14 examples. Try Bill split, Subscription audit or Meeting planner, then press a button to see the host event in the inspector.
- PDFKit lists the documents to send: Freelance invoice, Expense report, Move-out inspection, Registration form and Trip checklist. Edit a field and choose Apply Changes to update the AppKit view. Run `swift run Playground --pdfkit` to start there.
- MapKit lists Walking tour, Delivery run and Apartment shortlist. Run `swift run Playground --mapkit` to start there. Map tiles need internet access.

![OpenUI Apple playground](Sources/OpenUIApple/OpenUIApple.docc/Resources/Studio.png)

## Use the docs with a coding agent

Choose Setup for agents on a [guide page](https://ahmedfahim21.github.io/OpenUIApple/) and paste the instructions into Claude Code, Codex or Cursor. Copy Markdown copies the current article. Open sends a question and the public page link to your chosen assistant. Browse the [text index](https://ahmedfahim21.github.io/OpenUIApple/llms.txt) for all pages.

## Verify

Run `bash scripts/check.sh` to build in release mode, test the renderer and the conformance fixtures, and type-check the guide against the locked dependencies. Run `swift test` for a shorter feedback loop, or `swift test --filter ConformanceTests` for the spec suite alone. Run `bash scripts/sync-fixtures.sh` after updating the OpenUI dependency to copy its fixtures. Run `swift run Playground --examples` on a Mac with a graphical session to replay every sample and regenerate the gallery in `.build/gallery`. Run `bash scripts/docs.sh` with Xcode 27 and Node 22.15+ to build the DocC site and assistant indexes.

---

Built by [Ahmed Fahim](https://ahmedfahim.dev/) · [@ahmedfahim21](https://github.com/ahmedfahim21) · [MIT license](LICENSE)

<img src="Sources/Playground/openui-apple.svg" width="84" alt="OpenUI Apple logo">

# OpenUI Apple

A Swift package for rendering streamed OpenUI Lang in macOS apps. Bind AppKit controls, Swift Charts, MapKit routes and editable PDFKit forms to one document, and stream it from OpenUI Cloud or any OpenAI-compatible model.

[Developer guide](https://ahmedfahim21.github.io/OpenUIApple/) · [42 components](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) · [16 examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/) · [MIT](LICENSE)

“What if we stay another night in Kyoto?” A model can return a budget with a stepper for nights and a switch for the rail pass. Change either and the total updates locally. Ask for a walking tour and Apple Maps plans the real route. Ask about a lease and the PDF comes back with its risky clauses highlighted. Your app chooses which tools the model can use.

![OpenUI Apple playground](Sources/OpenUIApple/OpenUIApple.docc/Resources/StudioMac.png)

Try it in a minute, no key needed:

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git && cd OpenUIApple && swift run Playground
```

## Why AppKit, PDFKit and MapKit

OpenUI already renders in SwiftUI. This package targets the Mac frameworks those renderers leave out:

- AppKit and Swift Charts: real `NSStackView`, `NSTableView`, `NSDatePicker`, radio groups, a signature pad and grouped form rows, plus bar, line, area and pie charts, embeddable in any AppKit window or SwiftUI view.
- PDFKit: the same answer becomes a fillable PDF with radio buttons, multi-line fields and a signature field, or the drawn signature as ink. Charts print as vector graphics, Stamp and Watermark mark the pages, and edits in a `PDFView` flow back with `form.apply()`. `document.annotate(pdf)` highlights quoted clauses in a PDF the person already has.
- MapKit: `AppleTool.maps()` lets the model name places instead of guessing coordinates. Routes follow Apple Maps directions with real drive or walk times, `nearby` finds points of interest, Area shades a radius, LookAround shows the street, and `snapshotMaps()` prints the map into the PDF.

One `AppleDocument` drives all three, so an edit made in the PDF updates the AppKit totals and the map.

## Stream from a model

`ChatCompletions` streams an answer straight into `document.consume`, from OpenUI Cloud or any OpenAI-compatible endpoint. With OpenUI Cloud, send `document.cloudPrompt`: it carries this library so Cloud can check and repair the answer as it streams. Failures throw `ModelError` with the provider's message, and whatever arrived stays on screen. The playground has been run end to end with Claude Opus 5.5 through Anthropic's OpenAI-compatible endpoint and with Sarvam's `glm5.3-flash`. The [guide](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Stream-from-a-model) shows the code, including how to keep keys on your server.

## Spec coverage

The test suite runs the OpenUI Lang 1.0 conformance fixtures through the real renderer: 58 of 59 program cases, and 12 of 12 interaction cases clicked and typed into AppKit controls. The remaining case fails in the reference Swift parser and is tracked as a known issue. Incremental edits (`applyPatch`), spec-shaped host events with form state, custom actions and validation rules are all supported. Run `swift test --filter ConformanceTests` to reproduce the count.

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
- Create `let form = try document.makeForm()` and display `form.pdf` in PDFKit. Call `form.apply()` to validate edits and update dependent values together. Export an independent [fillable PDF](docs/signup.pdf) with `try document.pdf()`.

## Where it runs

The renderer targets macOS 14+. The answers travel further: open the exported [sign-up PDF](docs/signup.pdf) in Safari on iPhone or iPad, no app needed. See the [device guide](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Where-the-answer-can-go).

## Optional Mac playground

The sample app lets you inspect source, state and diagnostics alongside the rendered result. It replays local examples without a key (`swift run Playground`), and streams from a real model when you give it one. Map tiles require internet access.

Choose a tab to browse its examples. Press Command-I to inspect the request and program or Command-R to replay the stream.

- AppKit lists all 16 examples. Try Spending trend for Swift Charts, Bill split or Meeting planner, then press a button to see the host event in the inspector.
- PDFKit lists the documents, each showing a different capability: Freelance invoice (PAID stamp), Lease review (highlights in an existing PDF), Volunteer sign-up (radio buttons and a signature), Expense report (DRAFT watermark and a chart) and Kyoto trip pack (three pages with a printed map). Run `swift run Playground --pdfkit` to start there.
- MapKit lists Walking tour (walking directions), Delivery run (drive time per stop), Pharmacy nearby (search within a radius) and Apartment shortlist (Look Around). They ask Apple Maps, so they need internet. Run `swift run Playground --mapkit` to start there.

### Stream from a real model

Switch the toolbar from Saved to Live and each example you pick is generated afresh by your model, streaming into whichever tab is open. Each example sends its request with the facts a person would give (the figures, receipts, addresses or the lease to review), so the model builds a complete answer instead of asking for data. Generate (Command-R) asks again, the Ask field takes your own request, and answers are kept for the session so switching back costs nothing. Saved replays the recorded answers, offline.

Choose a model in Settings (Command-Comma): OpenUI Cloud, which checks each answer against this library and repairs it as it streams, or any OpenAI-compatible endpoint, including a local Ollama or LM Studio server. Test Connection checks it. Keys are saved in your Keychain, never in the repository. Environment variables work too, for scripts and CI:

```sh
# OpenUI Cloud: validates each answer against this library and repairs it as it streams
THESYS_API_KEY=sk-th-... swift run Playground

# Any OpenAI-compatible provider, or a local model with no key
OPENAI_API_KEY=sk-... OPENAI_MODEL=gpt-4.1-mini swift run Playground
OPENAI_BASE_URL=http://localhost:11434/v1 OPENAI_MODEL=llama3.2 swift run Playground
```

Settings win over the environment once you edit them. `OPENUI_MODEL` picks the Cloud model (default `openai/gpt-5.5`), and `THESYS_API_BASE_URL` points at another Gateway origin (default `https://api.thesys.dev`; the API lives under `/v1`). `--ask "Split a 96 dollar dinner three ways"` starts in Live with that request, and `--example "Lease review" --ask ""` generates one example live. `--example` alone opens an example in Saved. Without a model, Live opens Settings and says what is missing. A refused key or a cut-off answer is shown in red, never replaced by the saved answer.

## Use the docs with a coding agent

Choose Setup for agents on a [guide page](https://ahmedfahim21.github.io/OpenUIApple/) and paste the instructions into Claude Code, Codex or Cursor. Copy Markdown copies the current article. Open sends a question and the public page link to your chosen assistant. Browse the [text index](https://ahmedfahim21.github.io/OpenUIApple/llms.txt) for all pages.

## Verify

Run `bash scripts/check.sh` to build in release mode, test the renderer and the conformance fixtures, and type-check the guide against the locked dependencies. Run `swift test` for a shorter feedback loop, or `swift test --filter ConformanceTests` for the spec suite alone. Run `bash scripts/sync-fixtures.sh` after updating the OpenUI dependency to copy its fixtures. Run `swift run Playground --examples` on a Mac with a graphical session and internet to replay every sample, check every lease quote and map result, and regenerate the gallery in `.build/gallery`. For native window captures on macOS 14.4 or later, run `swift run Playground --gallery --capture .build/light --light` and repeat with `.build/dark --dark`. Keep the playground in front until it closes. Run `bash scripts/docs.sh` with Xcode 27 and Node 22.15+ to build the DocC site and assistant indexes.

---

Built by [Ahmed Fahim](https://ahmedfahim.dev/) · [@ahmedfahim21](https://github.com/ahmedfahim21) · [MIT license](LICENSE)

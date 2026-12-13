<h1 align="center"><img src="Sources/Playground/openui-apple.svg" width="44" align="absmiddle" alt=""> OpenUI Apple</h1>

<p align="center">A native OpenUI renderer for AppKit and SwiftUI hosts.<br>Embed streaming, interactive answers in your Mac app with Swift Package Manager.</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Watch-the-renderer">Renderer demo</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/">52 components</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/">30 examples</a> ·
  <a href="LICENSE">MIT</a>
</p>

`OpenUIApple` parses streamed OpenUI Lang, renders native controls and keeps their bindings alive across model patches. Feed it text from your own backend or use the bundled streaming client. Your app owns the window, model credentials and action handlers.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices~dark.png">
  <img width="100%" src="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices.png" alt="A podcast dashboard on Mac. Its widget and Apple Watch snapshot show the same 12,480 listeners and 4,286 downloads.">
</picture>

## Install

Add the package in Xcode or use these entries in `Package.swift`. The Mac renderer requires macOS 14 or later and Swift 6.4 (Xcode 27).

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", branch: "main")
```

Link the product that matches each target.

| Product | Target | API |
| --- | --- | --- |
| `OpenUIApple` | macOS app | `AppleDocument`, `AnswerView`, `AnswerMap`, PDF forms and model streaming |
| `OpenUIAppleWidgets` | Widget extensions and companion apps | `AnswerEntry`, `AnswerWidgetView` and Live Activity content on iOS |

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

The [playground](#examples) is a sample host. Neither library requires it. The renderer and the SwiftUI integration share the OpenUI language core.

## Embed the renderer

Create one `AppleDocument` per answer. Retain it alongside an `AnswerView` and call `display(_:)` when the document changes. This controller feeds three local chunks through the same API your model stream uses.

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

The [guide](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/) covers SwiftUI hosting, errors, queries, mutations and [streaming from a model](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Stream-from-a-model).

## Reuse the document across Apple frameworks

A model can generate a comparison table for one request and a map for the next. Both arrive through `AppleDocument`. Integrate the destinations your app supports once, then use the current document to populate them.

| Host integration | Package API |
| --- | --- |
| Stream an answer | Pass deltas to `push(_:)` and call `finish()`, or pass an async stream to `consume(_:)`. |
| Update a control while someone types | `applyPatch(_:)` reconciles a model edit while preserving unrelated local values and focus. |
| Handle an action | Receive `HostAction` with form values and event JSON. Register a `CustomAction` to expose a host function. |
| Edit a generated PDF | `makeForm()` creates the form. After review, `form.apply()` writes edited fields back to the document. [Open a sample PDF](docs/signup.pdf). |
| Plot places | `AnswerMap` displays pins, routes and regions derived from the answer. |
| Publish selected values | `widgetEntry(title:primary:secondary:date:)` returns a value snapshot. The host controls storage, updates and cross-device delivery. |

The podcast dashboard above exports two metrics. The widget and Watch app can decode this snapshot without loading the prompt, model client or Mac renderer.

```swift
let entry = try document.widgetEntry(
    title: "Listening room", primary: "Listeners", secondary: "Downloads"
)
let data = try JSONEncoder().encode(entry)
```

For a checklist, pass `.progress(current: 2, total: 3)` as the `visual` argument to `AnswerEntry`. `AnswerWidgetView` draws a ring while Shortcuts can still read the selected metrics. See [how to map tables, dates and checklists to widgets](Sources/Playground/WidgetExamples.swift).

![OpenUI Lang branches into SwiftUI and AppKit. AppleDocument connects AppKit controls to PDFs, maps, calendar drafts, charts, widgets and Live Activities.](Sources/OpenUIApple/OpenUIApple.docc/Resources/OpenUIAppleArchitecture.png)

## Live models

`ChatCompletions` streams from OpenUI Cloud or any OpenAI-compatible endpoint straight into `document.consume`. Send `document.cloudPrompt` to Cloud and it checks and repairs answers against this library as they stream. Failures throw `ModelError`; what arrived stays on screen.

## Spec coverage

59 of 59 OpenUI Lang 1.0 program fixtures and 12 of 12 interaction fixtures pass, clicked and typed into real AppKit controls. Incremental edits, spec-shaped host events, custom actions and validation are supported.

```sh
swift test --filter ConformanceTests
```

Measure native layout with `OPENUI_BENCH=1 swift test -c release --filter StreamingTests`. [See workloads and results](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Measure-streaming). The fixture suite uses its own schema. The 52 components in the Apple catalog are a separate measure.

## Examples

### Replay a stream and edit a PDF

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
./scripts/playground.sh
```

The sample host replays saved OpenUI Lang without a model key. Two examples exercise state preservation.

1. In Print break-even, press Command-R and type 18 while the quote streams in. The supplier revises its setup fee. The quote drops from $78 to $63 and your quantity stays put.
2. In PDFKit, open Catering order. Change 28 standard meals to 31 and choose Apply Changes. The Mac row updates and the total flashes from $416 to $452.

<a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/">
  <picture>
    <source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/PressCompare~dark.png">
    <source media="(prefers-reduced-motion: reduce)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/PressCompare.png">
    <img width="100%" src="assets/readme/Edits.gif" alt="Recorded playground replay showing the typed quantity surviving a streamed update, followed by an edit to a PDF and the recalculated Mac total.">
  </picture>
</a>

[Watch the 15-second recording with playback controls](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/)

### MapKit, WidgetKit and ActivityKit

The delivery examples use the same four stops to demonstrate two host implementations. The Mac target renders the route and a widget snapshot. The iOS target publishes progress to a Live Activity.

![Four stops in Apple Maps, a widget with nine parcels left and an iPhone Live Activity showing Bookshop Mitte next](Sources/OpenUIApple/OpenUIApple.docc/Resources/DeliveryLive.png)

Run `swift run DeliveryBoard` on Mac and check Bookshop Mitte. The widget preview drops to eight parcels and the next stop changes to Clinic Prenzlauer Berg. The [iPhone sample](Examples/Delivery) runs the Live Activity. The samples keep progress locally. Apple Maps needs internet access.

To try your own values, choose WidgetKit or ActivityKit in the playground, then Test in Device Hub. [Run on an iPhone, iPad or Watch simulator](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Test-the-current-answer-in-Device-Hub).

### Shortcuts on iPhone

The [App Intents example](Examples/Simulator/Shortcuts.swift) exposes two actions over an `AnswerEntry`. Read Saved Answer returns a summary. Get Primary Metric returns a string for the next Shortcuts action. [Run the delivery and print quote recipes](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Use-an-answer-in-Shortcuts).

### Playground reference

| Tab | Shows |
|---|---|
| AppKit | All 30 examples, including a Hubble image gallery, a ranked train shortlist and a festival calendar. Press a button to see the host event (Command-I). |
| PDFKit | Invoice with a PAID stamp, lease with highlights, sign-up with a signature, expense report, trip pack with a printed map, bike return, catering order. |
| MapKit | Walking tour, delivery run with drive times, pharmacy nearby, apartment shortlist with Look Around. Needs internet. |
| WidgetKit | [Five editable examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Choose-a-widget-layout) across small, medium, large and extra large. Export Widget.json for the [Watch sample](Examples/Watch). |
| ActivityKit | Lock Screen preview; the [iOS example](Examples/Delivery) runs a real Live Activity. |
| EventKit | An unsaved meeting draft across four time zones, exported as .ics. |
| Charts | Plots the numeric columns of the current table; exports CSV. |
| Quick Look | Opens the current PDF for review. |

For a live request, configure OpenUI Cloud or an OpenAI-compatible endpoint in Settings (Command-Comma), then select Live. The sample stores credentials in Keychain. Environment variables are also supported.

```sh
THESYS_API_KEY=sk-th-... ./scripts/playground.sh                                    # OpenUI Cloud
OPENAI_API_KEY=sk-... OPENAI_MODEL=gpt-4.1-mini ./scripts/playground.sh             # OpenAI-compatible
OPENAI_BASE_URL=http://localhost:11434/v1 OPENAI_MODEL=llama3.2 ./scripts/playground.sh  # local, no key
./scripts/playground.sh --example "Lease review" --ask ""                           # one example, live
```

`OPENUI_MODEL` sets the Cloud model (default `openai/gpt-5.5`). `THESYS_API_BASE_URL` points at another Gateway. `--pdfkit` and `--mapkit` start on a tab. A refused key or cut-off answer shows in red, never replaced by a saved answer.

## For coding agents

Each [guide page](https://ahmedfahim21.github.io/OpenUIApple/) has Setup for agents, Copy Markdown and Open in your assistant. All pages: [llms.txt](https://ahmedfahim21.github.io/OpenUIApple/llms.txt).

## Verify

- `bash scripts/check.sh`: release build, tests, conformance fixtures and a type-check of the guide.
- `bash scripts/check-extensions.sh`: type-checks the widget product and the iPhone examples (iOS, watchOS and visionOS simulator SDKs).
- `./scripts/playground.sh --examples`: replays every example, checks every lease quote and map result, and rebuilds the gallery. Needs a graphical session and internet.
- `./scripts/playground.sh --gallery --capture .build/light --light`: native window captures (macOS 14.4+); repeat with `.build/dark --dark`. Keep the window in front until it closes.
- `bash scripts/docs.sh`: builds the DocC site (Xcode 27, Node 22.15+).
- `bash scripts/sync-fixtures.sh`: copies the spec fixtures after an OpenUI update.

---

The exhibit example includes three Hubble photographs. See the [image credits](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Exhibit-cover) for the individual sources.

Built by [Ahmed Fahim](https://ahmedfahim.dev/) · [@ahmedfahim21](https://github.com/ahmedfahim21) · [MIT license](LICENSE)

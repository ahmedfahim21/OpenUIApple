<h1 align="center"><img src="Sources/Playground/openui-apple.svg" width="44" align="absmiddle" alt=""> OpenUI Apple</h1>

<p align="center">A Swift package that renders streaming OpenUI Lang as native Mac controls.<br>Turn a live answer into an editable PDF, a route, a widget or a Live Activity.</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Watch-the-renderer">Watch the demo</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/">52 components</a> ·
  <a href="https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/">30 examples</a> ·
  <a href="LICENSE">MIT</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices~dark.png">
  <img width="100%" src="Sources/OpenUIApple/OpenUIApple.docc/Resources/ListeningDevices.png" alt="A podcast dashboard on Mac. Its widget and Apple Watch snapshot show the same 12,480 listeners and 4,286 downloads.">
</picture>

A producer asks “How did the podcast do this week?” On the Mac, they can compare episodes, adjust a goal and switch to monthly figures. On the way to the studio, two numbers are enough. Your app chooses which metrics to share with a widget or Apple Watch.

## Try the playground

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
./scripts/playground.sh
```

The Mac playground includes saved answers you can replay without a key. Try these two edits.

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

## From a route to the next stop

The dispatcher needs a map of Berlin. The driver needs the next address on the Lock Screen. Both can work from the same delivery plan.

![Four stops in Apple Maps, a widget with nine parcels left and an iPhone Live Activity showing Bookshop Mitte next](Sources/OpenUIApple/OpenUIApple.docc/Resources/DeliveryLive.png)

Run `swift run DeliveryBoard` on Mac and check Bookshop Mitte. The widget preview drops to eight parcels and the next stop changes to Clinic Prenzlauer Berg. The [iPhone sample](Examples/Delivery) runs the Live Activity. The samples keep progress locally. Apple Maps needs internet access.

To try your own values, choose WidgetKit or ActivityKit in the playground, then Test in Device Hub. [Run on an iPhone, iPad or Watch simulator](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Test-the-current-answer-in-Device-Hub).

## How it fits your app

OpenUI Apple shares the language core with the SwiftUI renderer. Embed `AnswerView` in AppKit or host it in SwiftUI. One `AppleDocument` holds the streamed program, local edits and follow-up patches. Your app can read that state to build a PDF, draw a route or export a snapshot without parsing the answer again.

![OpenUI Lang branches into SwiftUI and AppKit. AppleDocument connects AppKit controls to PDFs, maps, calendar drafts, charts, widgets and Live Activities.](Sources/OpenUIApple/OpenUIApple.docc/Resources/OpenUIAppleArchitecture.png)

## Install

macOS 14+, Swift 6.4 (Xcode 27). Add the package, then link the `OpenUIApple` product.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", branch: "main")
```

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

## Quick start

Three local chunks, no model needed. For a network stream, pass text chunks to `document.consume(_:)`.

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

## One answer, every view

- Edits survive while the rest of the answer streams in.
- `applyPatch(_:)` applies the model’s follow-up edits without touching what the person typed.
- Buttons reach your app as `HostAction`, with form values and the spec’s event JSON. Register a `CustomAction` to let the model call your code.
- `AnswerMap` shows the answer’s places. `makeForm()` shows it as an editable PDF; `form.apply()` brings edits back.
- `pdf()` exports an independent [fillable PDF](docs/signup.pdf) that opens in Safari on iPhone and iPad. The [device gallery](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Where-the-answer-can-go) shows real captures.

## Spec coverage

59 of 59 OpenUI Lang 1.0 program fixtures and 12 of 12 interaction fixtures pass, clicked and typed into real AppKit controls. Incremental edits, spec-shaped host events, custom actions and validation are supported.

```sh
swift test --filter ConformanceTests
```

Measure native layout with `OPENUI_BENCH=1 swift test -c release --filter StreamingTests`. [See workloads and results](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Measure-streaming). The fixture suite uses its own schema. The 52 components in the Apple catalog are a separate measure.

## Live models

`ChatCompletions` streams from OpenUI Cloud or any OpenAI-compatible endpoint straight into `document.consume`. Send `document.cloudPrompt` to Cloud and it checks and repairs answers against this library as they stream. Failures throw `ModelError`; what arrived stays on screen.

## Playground

| Tab | Shows |
|---|---|
| AppKit | All 30 examples, including a Hubble image gallery, a ranked train shortlist and a festival calendar. Press a button to see the host event (Command-I). |
| PDFKit | Invoice with a PAID stamp, lease with highlights, sign-up with a signature, expense report, trip pack with a printed map, bike return, catering order. |
| MapKit | Walking tour, delivery run with drive times, pharmacy nearby, apartment shortlist with Look Around. Needs internet. |
| WidgetKit | Small and medium layouts; saves Widget.json for the [Watch sample](Examples/Watch). |
| ActivityKit | Lock Screen preview; the [iOS example](Examples/Delivery) runs a real Live Activity. |
| EventKit | An unsaved meeting draft across four time zones, exported as .ics. |
| Charts | Plots the numeric columns of the current table; exports CSV. |
| Quick Look | Opens the current PDF for review. |

Switch the toolbar from Saved to Live to generate each example with your model. Every example sends its request with the facts a person would give, so answers come back complete. Pick a model in Settings (Command-Comma): OpenUI Cloud, or any OpenAI-compatible endpoint, including local Ollama or LM Studio. Keys live in your Keychain.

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

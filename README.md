<img src="Sources/Playground/openui-apple.svg" width="84" alt="OpenUI Apple logo">

# OpenUI Apple

A native AppKit renderer for OpenUI Lang, distributed as a Swift package. One streamed answer drives AppKit controls, Swift Charts, fillable PDFs, Apple Maps routes and widgets.

[Watch the 60-second demo](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Watch-the-renderer) · [Guide](https://ahmedfahim21.github.io/OpenUIApple/) · [52 components](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) · [30 examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/) · [MIT](LICENSE)

![Berlin route in AppKit, a WidgetKit preview with nine parcels remaining, and the iPhone Lock Screen Live Activity showing Bookshop Mitte next](Sources/OpenUIApple/OpenUIApple.docc/Resources/DeliveryLive.png)

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git && cd OpenUIApple && ./scripts/playground.sh
```

For the Berlin route pictured above, run `swift run DeliveryBoard` from the repository. Check Bookshop Mitte and watch the next stop and parcel count change. The route uses Apple Maps and needs internet access. The floating WidgetKit preview uses the board’s two summary metrics. The [iPhone sample](Examples/Delivery) runs the Live Activity on the Lock Screen. Each app keeps its progress locally.

In the playground, edit a quote and choose WidgetKit → Test in Device Hub to run the selected metrics on an iPhone, iPad or Apple Watch simulator. ActivityKit offers the same action for iPhone. [Try the simulator walkthrough](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/gettingstarted/#Test-the-current-answer-in-Device-Hub).

### Try the playground

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Sources/OpenUIApple/OpenUIApple.docc/Resources/PressCompare~dark.png">
  <img src="Sources/OpenUIApple/OpenUIApple.docc/Resources/PressCompare.png" alt="The Mac playground compares two print quotes. For 24 posters the press saves $12.">
</picture>

Open Print break-even. Press Command-R and type 18 while the quote streams in. A recorded price change moves the break-even point to 15 posters and preserves your edit. In PDFKit, open Catering order, change 28 standard meals to 31 and choose Apply Changes. With the inspector closed in a wide window, the AppKit total beside the PDF changes from $416 to $452.

[Watch both edits in 15 seconds](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/). No key needed. The playground replays saved answers, or generates fresh ones with your model.

## Why this renderer

OpenUI Apple uses the same language core as the SwiftUI renderer. Its AppKit controls and editable PDFs share one document, so changing a quantity in the PDF updates the total on the Mac.

![OpenUI Lang branches into SwiftUI and AppKit. AppleDocument connects AppKit controls to PDFs, maps, calendar drafts, charts, widgets and Live Activities.](Sources/OpenUIApple/OpenUIApple.docc/Resources/OpenUIAppleArchitecture.png)

- AppKit and Swift Charts. Native stacks, tables, date pickers, radio groups and a signature pad, plus bar, line, area and pie charts. Embeds in any AppKit window or SwiftUI view.
- PDFKit. Answers become fillable PDFs with signatures, stamps, watermarks and vector charts. Edits in the PDF flow back. `annotate(_:)` highlights clauses in a PDF the person already has.
- MapKit. The model names places; Apple Maps supplies the coordinates, real walking and driving routes, nearby search and Look Around.
- WidgetKit and ActivityKit. `OpenUIAppleWidgets` shows chosen metrics in small and medium widgets and follows a task in an iPhone Live Activity. [Run the delivery demo](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Run-a-Live-Activity).
- Files and apps. Hand reviewed PDFs to ShareLink, Shortcuts, Quick Look and Spotlight. Export tables for Numbers, draft EventKit meetings, open stops in Maps.

One `AppleDocument` drives the Mac views. Edit the PDF and the AppKit totals and the map update. The examples use local data; your app owns permissions, persistence and sync.

## Spec coverage

59 of 59 OpenUI Lang 1.0 program fixtures and 12 of 12 interaction fixtures pass, clicked and typed into real AppKit controls. Incremental edits, spec-shaped host events, custom actions and validation are supported.

```sh
swift test --filter ConformanceTests
```

Measure native layout with `OPENUI_BENCH=1 swift test -c release --filter StreamingTests`. [See workloads and results](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Measure-streaming). The fixture suite uses its own schema. The 52 components in the Apple catalog are a separate measure.

## Live models

`ChatCompletions` streams from OpenUI Cloud or any OpenAI-compatible endpoint straight into `document.consume`. Send `document.cloudPrompt` to Cloud and it checks and repairs answers against this library as they stream. Failures throw `ModelError`; what arrived stays on screen.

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

# Build your first answer

Add an interactive checklist to an existing Mac app, then reuse the same controller in SwiftUI.

## What you’ll build

Start with a local response so you can see how the pieces fit together before connecting a model. The window displays a heading and a checkbox labeled “Pack charger.” You can check it immediately. When you switch to a network response, the view and its event handling stay the same.

There are two objects to keep alive. The document holds the answer and the changes someone makes. The view owns the AppKit controls. The controller connects them and decides when a new answer begins.

## Install with Swift Package Manager

In Xcode, choose File → Add Package Dependencies, paste the repository URL and choose Up to Next Major Version starting at 1.0.0. Add the OpenUIApple product to your app target. Use macOS 14 or later and Swift 6.4 with Xcode 27.

```
https://github.com/ahmedfahim21/OpenUIApple.git
```

For a package, add the following entries to the dependencies of your package and target respectively.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", from: "1.0.0")
```

```swift
.product(name: "OpenUIApple", package: "OpenUIApple")
```

## Render your first answer

Set `AnswerController()` as your window’s content view controller, or embed it in SwiftUI using the next example. Keep a document and a view alive together. Forward each new text chunk to ``AppleDocument/push(_:)``, including newlines between statements. Call ``AppleDocument/finish()`` at the end.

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

### Check the result

After the first chunk, the document knows the card will contain two children. The second chunk resolves the heading. The third adds the checkbox. Each call to `push` sends only the new text. In this short example the calls run in one event loop turn, so the window may draw once. Use Replay in the playground to see the intermediate steps.

If the window is empty, check that the controller retains the document, sets its change handler before the first chunk and preserves the newline between statements. Read ``AppleDocument/errors`` after the stream ends.

## Use the same answer in a SwiftUI window

Keep your window, navigation and commands in SwiftUI. Wrap the controller above where the answer belongs, such as the detail pane of a `NavigationSplitView`. SwiftUI keeps the controller alive while the pane retains its identity.

```swift
import SwiftUI

struct AnswerPane: NSViewControllerRepresentable {
    func makeNSViewController(context: Context) -> AnswerController {
        AnswerController()
    }

    func updateNSViewController(_ controller: AnswerController, context: Context) {
        // The controller subscribes to document changes in viewDidLoad.
    }
}
```

## Review changes in PDFKit

Choose PDFKit in the playground and open Volunteer sign-up. Change Alex Morgan to Mira and choose Apply Changes. The AppKit form and its status line now show Mira. Clear the name in the PDF and try again. Validation keeps the previous answer intact.

Keep the ``AnswerForm`` alongside your `PDFView`. Commit active typing before calling ``AnswerForm/apply()``. Changed fields update together, so a dependent query sees the final values. A stale preview cannot overwrite a newer answer.

```swift
import PDFKit

@MainActor
func preview(_ document: AppleDocument, in view: PDFView) throws -> AnswerForm {
    let form = try document.makeForm()
    view.document = form.pdf
    return form
}

@MainActor
func applyChanges(_ form: AnswerForm, in view: PDFView) throws {
    guard view.window?.makeFirstResponder(nil) == true else { return }
    try form.apply()
}
```

## Take a form into Preview

In <doc:Examples>, try Volunteer sign-up. Choose a shift, sign in the pad and export the PDF. Open it in Preview: the fields stay editable and your signature is on the page. The exported file is independent of the live window.

Call this function from your save command with the controller’s current document and the URL the person chose.

```swift
import PDFKit

@MainActor
func saveForm(_ document: AppleDocument, to url: URL) throws {
    let pdf = try document.pdf()
    guard pdf.write(to: url) else { throw CocoaError(.fileWriteUnknown) }
}
```

Text inputs, checkboxes, selections and radio buttons remain editable, and an unsigned Signature becomes a signature field. Charts print as vector graphics, tables as ruled rows, and Stamp and Watermark mark the page. Action buttons stay in the app. [Open the sample sign-up PDF](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf).

## Review a PDF someone already has

A person opens a lease and asks what to watch out for. Send the lease's text to the model and ask for `Highlight(quote, note, tone)` components. Show the answer in an ``AnswerView``, then pass the original PDF to ``AppleDocument/annotate(_:)``. Each quote is highlighted where it appears, its note is added in the margin, and any quote the PDF does not contain comes back as an issue instead of silently disappearing.

```swift
import PDFKit

@MainActor
func review(_ lease: PDFDocument, with answer: AppleDocument, in view: PDFView) -> [String] {
    let missing = answer.annotate(lease)
    view.document = lease
    return missing.map(\.message)
}
```

Try Lease review in <doc:Examples>. The PDFKit tab shows the lease itself with six marked clauses.

## Use real places and routes

Models guess coordinates badly. Register ``AppleTool/maps()`` and the model can name places instead: the `places`, `directions` and `nearby` queries ask Apple Maps, and their results feed `Map`, `Route`, `Metric` and `Table` like any other query. A route then follows real streets, and its minutes and distance are Apple's, not the model's. Each call sends the place names to Apple Maps.

```swift
@MainActor
func makeTripDocument() throws -> AppleDocument {
    try AppleDocument(components: [], tools: AppleTool.maps())
}
```

```
walk = Query("directions", {stops: ["Louvre Museum", "Pont Neuf"], near: "Paris", mode: "walking"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
root = Card([Metric("Walking time", walk.minutes + " min"), Route(walk.stops, walk.path)])
```

To print maps as images instead of coordinates, call ``AppleDocument/snapshotMaps()`` before creating the PDF.

```swift
@MainActor
func printablePDF(_ document: AppleDocument) async throws -> PDFDocument {
    try await document.snapshotMaps()
    return try document.pdf()
}
```

## Stream from a model

``ChatCompletions`` streams an answer from OpenUI Cloud or any OpenAI-compatible endpoint, and its stream goes straight into ``AppleDocument/consume(_:)``. With OpenUI Cloud, send ``AppleDocument/cloudPrompt``: it carries your library, so Cloud checks the answer against it and repairs errors as it streams. With any other provider, send ``AppleDocument/prompt``.

```swift
@MainActor
func answer(_ request: String, in document: AppleDocument, key: String) async throws {
    let model = ChatCompletions.openUICloud(apiKey: key)
    try await document.consume(model.stream(system: document.cloudPrompt, user: request))
}
```

A provider key must not ship inside your app. In production, point the client at your own backend, which adds the key and forwards the request. Leave `apiKey` empty:

```swift
@MainActor
func answerThroughBackend(_ request: String, in document: AppleDocument) async throws {
    let backend = ChatCompletions(baseURL: URL(string: "https://api.example.com/openui")!, model: "openai/gpt-5.5")
    try await document.consume(backend.stream(system: document.cloudPrompt, user: request))
}
```

The stream throws ``ModelError`` when the endpoint refuses the request, reports an error, stops at its output limit or closes early. The partial answer stays visible, so show the error beside it.

## Register an AppKit component

Suppose your venue already uses an AppKit capacity meter. Register it once with the document so the model can place it next to a guest stepper. The argument names match the decoded payload. AppKit creates the meter once and updates its value as the count changes.

```swift
@MainActor
func venueAnswer(in view: AnswerView) throws -> AppleDocument {
    struct Attendance: Decodable { let guests: Int }
    let meter = NativeComponent("Capacity", arguments: ["guests"],
        description: "Occupied seats in the 80-seat studio",
        make: {
            let indicator = NSLevelIndicator()
            indicator.levelIndicatorStyle = .continuousCapacity
            indicator.maxValue = 80
            indicator.warningValue = 70
            indicator.criticalValue = 80
            indicator.setAccessibilityLabel("Occupied seats")
            return indicator
        },
        update: { (indicator: NSLevelIndicator, value: Attendance) in
            indicator.integerValue = value.guests
        },
        pdfText: { "\($0.guests) of 80 seats occupied" })
    let model = try AppleDocument(components: [meter])
    model.onChange = { [weak model, weak view] in
        if let model { view?.display(model) }
    }
    model.push("""
    $guests = 69
    root = Column([Stepper("Guests", 0, 80, $guests), Capacity($guests)])
    """)
    model.finish()
    return model
}
```

Keep the returned document alive. Increase Guests to 70 to reach the warning threshold. Export the answer and the PDF reads “70 of 80 seats occupied.” Use the document’s prompt when connecting a model so it knows the new signature. Keep the update closure free of side effects because streaming can call it more than once.

## Connect a backend

Use the [component spec](https://ahmedfahim21.github.io/OpenUIApple/openui-spec.json) with the official TypeScript prompt generator, or use the [model prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) directly. Export ``AppleDocument/specJSON`` instead when you register custom components. Keep the order of the properties intact.

```typescript
import { readFileSync } from "node:fs";
import { generateSystemPrompt } from "@openuidev/lang-core";

const library = JSON.parse(readFileSync("openui-spec.json", "utf8"));
const systemPrompt = generateSystemPrompt({ library });
```

## Choose which actions to handle

Buttons update the local store with `@Set` and `@Reset` without asking your app. To request a follow-up, open a link or run an action of your own, pass a handler. Your app decides whether to act. No link opens automatically, so check URLs against an allowlist before presenting them.

```swift
let model = try AppleDocument(components: []) { event in
    switch event.request {
    case .continueConversation(let message, _):
        print("Review follow-up", message, event.formStateJSON)
    case .openURL(let url):
        print("Review destination", url)
    case .custom(let name, let params):
        print("Run", name, params)
    }
}
```

Each event includes the values of the form its button belongs to, and ``HostAction/json`` gives the whole event in the shape the OpenUI Lang specification defines. To let the model call an action of your own, such as copying an invoice summary, register a ``CustomAction``. See <doc:Streaming> for details.

## Connect data and actions

Register typed operations using ``AppleTool``. A query runs after the stream finishes, then again when its inputs change. The host decides how to contact a service. The playground’s Print quote example uses in-memory handlers.

A mutation needs an explicit button press. Use `@Run` with a named mutation. Later steps wait for success. The renderer never automatically retries a write. Authorize every request in the host and confirm any irreversible operation. Cancelling the document cannot undo a completed server operation.

Read ``AppleDocument/pendingTools`` to show progress and ``AppleDocument/toolFailures`` to offer retry. A document accepts up to 32 tool statements. Refresh intervals are bounded to one second through one day. Reset cancels outstanding work.

## Optional playground

These guides track `main`. For the unreleased examples and APIs below, use this checkout or select Branch and enter `main` in Xcode. Keep the version rule above for the stable release.

The repository includes a standalone Mac app with 35 examples, from a freelance invoice to a lease review and a delivery run. Only the OpenUIApple library belongs in your target.

@Image(source: "Studio.png", alt: "The Mac playground showing podcast metrics for the selected week.")

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
./scripts/playground.sh
```

The launcher links the playground against the active Xcode SDK so AppKit can use the current system appearance. The macOS deployment target stays at 14.

### Find and inspect a component

Press Command-F and type `Input posters`. The sidebar filters the examples for the current destination. Select Print break-even. To see all the components used here, click the magnifying glass in the search field. Each count tells you how many examples use that component. Clear the field to restore the list.

Option-click the Posters field or press Command-I and choose Input in the inspector. The source editor selects its named declaration. The inspector shows the native NSTextField, its binding to `$qty`, the current value and the validation rules. Choose Document overview to see the full state and the latest host event.

@Image(source: "InspectField.png", alt: "The Posters input selected in the inspector. Its source, native NSTextField, $qty binding, value of 24 and input rules appear beside the quote.")

Press Command-R and type 18 in the first field as the rest of the answer streams in. The inspector follows the same control through the supplier’s follow-up. Its setup fee falls from $60 to $45. The quote changes from $78 to $63 while your quantity stays at 18.

To open the inspector from the terminal, run `./scripts/playground.sh --example "Print break-even" --inspect qty`. The final argument names a mounted statement in the example.

The playground streams local example programs, so no model key is required. To watch a real model build the answer, choose OpenUI Cloud or an OpenAI-compatible endpoint in Settings (Command-Comma), then switch the toolbar from Saved to Live. Each example is generated afresh from its request and the facts that come with it, and the Ask field takes your own request. Keys are kept in your Keychain. Map tiles need an internet connection.

## Plan a workshop

A bookbinding class has six seats per table. The organizer wants to see who fits, the supplier needs a purchase order, and the person at the door needs a count. Generate one plan. Keep the guest count in `$guests` and calculate every output from that value.

Run `./scripts/playground.sh --pdfkit --example "Workshop plan"` on main. Widen the window and close the inspector to show AppKit beside the PDF.

@Image(source: "Workshop.png", alt: "Six tables open for 31 guests, with one seat occupied at the sixth table. The order totals $156.")

1. Choose Use answer → Save Session Checkpoint. Each dot on the plan represents a guest.
2. In the shaded PDF field, replace 31 with 37 and choose Apply Changes. Table seven opens. Four paper packs still cover the class, so the total increases by exactly one table hire, from $156 to $174.
3. Switch to Charts to compare supply costs. In WidgetKit the ring shows 37 of 48 seats. EventKit prepares a draft using the start hour. Check the date and time zone before sharing it.
4. Return to PDFKit and choose Use answer → Restore Session Checkpoint. Table seven closes again. The checkpoint lives in this Playground session.

The answer uses `@Each` to place each guest, `@Ceil` to round up orders and a `Diagram` to draw the plan. The PDF contains vector marks and selectable labels. In AppKit, Option-click the diagram and try light or dark appearance independently of the window. In your host, set `answer.componentAppearance = { id, _ in id == "plan" ? NSAppearance(named: .darkAqua) : nil }` to override this statement only.

## Register a calculation

Dispatch ledger takes a different route. A warehouse supplies a packing rule, and the model uses it to show how many cartons the evening shift needs. With 360 orders left, try filtering for PK-3000. Filtering changes the visible rows while the calculation and CSV still cover all 360. Move the slider and open ActivityKit to preview progress.

Use the document’s prompt when generating with custom functions. The downloadable catalog contains only built-ins. Keep functions deterministic and free of side effects because the renderer can evaluate them again after each edit. Here the host supplies a fixed clock and random draw for repeatable tests.

```swift
@MainActor
func packingDocument() throws -> AppleDocument {
    let cartons = AppleFunction("Cartons", parameters: [
        .init("units", .number), .init("capacity", .number)
    ], returns: .number, description: "Whole cartons for the remaining parcels.") { args in
        guard case .number(let units)? = args["units"]?.kind,
              case .number(let capacity)? = args["capacity"]?.kind,
              units.isFinite, capacity.isFinite,
              units >= 0, capacity >= 1,
              units.rounded() == units, capacity.rounded() == capacity
        else { throw CocoaError(.coderInvalidValue) }
        return .number(ceil(units / capacity))
    }
    let model = try AppleDocument(functions: [cartons], environment: .init(
        clock: { Date(timeIntervalSince1970: 1_800_000_000) },
        timeZone: .gmt, random: { 0.5 }))
    model.push("$sent = 1640\nroot = Metric(\"Cartons\", @Cartons(2000 - $sent, 12))")
    model.finish()
    return model
}
```

### Keep a review queue

In Café rehearsal, reveal the French phrase, mark it for practice and save a checkpoint. Move on and restore. The current phrase, visible side and queue return together. Your app decides which edits to preserve.

```swift
@MainActor
func resumeLesson(_ lesson: AppleDocument) throws -> AppleDocument {
    let saved = try lesson.storedMessage(fields: ["$i", "$flip", "$review"])
    let copy = try AppleDocument()
    try copy.restore(StoredAnswer(reading: saved.encoded))
    return copy
}
```

The field list limits saved edits. The message still contains the entire original program, including literal values. Store it as private content. Only restore trusted messages with the same registered functions and tools. Finishing a restored answer can run its queries. A partial message waits for `finish()`.

For date arithmetic, change the lead time in Market countdown. Only the artwork deadline should move. For a comparison with competing goals, change the deposit in Studio equipment and compare monthly payments against total interest. Find the complete programs in <doc:Examples> and the expression signatures in <doc:Components>.

## Try the same answer in another destination

The destination bar sits above the answer. Switching views keeps the current example when it is compatible. Otherwise the sidebar selects the last compatible example you used. Start in Saved mode to try the following without a model key.

### Choose a widget layout

A rider returning a bike wants to see how many items are still missing. The rental desk needs the refund amount. Your app can use one checklist for both. Show a progress ring on the Home Screen and expose the refund to Shortcuts as a metric.

@Image(source: "WidgetLayouts.png", alt: "A countdown highlights May 14, bars compare occupied seats, a ring shows two of three returns, a shopping list shows two items and one more, and a podcast dashboard shows listeners and listening time.")

Run `./scripts/playground.sh --widgetkit --example "Bike return"` from the checkout. Choose Edit in AppKit, check the helmet, then switch back to WidgetKit. The ring fills and the refund rises from $55 to $75. Choose Metrics to see the amounts instead.

Choose a saved answer in the sidebar. Use Small + Medium to compare sizes side by side, then switch to Large or Extra large to see which details fit.

| Saved answer | Change in AppKit | What to look for in WidgetKit |
| --- | --- | --- |
| Workshop plan | Change guests to 37 | The ring fills to 37 of 48 seats. |
| Market countdown | Move the opening date | The countdown follows opening day, independent of the printing deadline. |
| Bike return | Return the helmet | Progress moves from 67% to 100% as the last check clears. |
| Venue capacity | Raise walk-ins from 8 to 12 | The bars show each group’s share of 112 occupied seats. Even the unchanged groups get shorter bars. |
| Coffee stock | Plan for four days at 64 cups a day | The list calls for five bags of coffee, 256 cups and 256 lids. The small widget counts the hidden item. |
| Festival planner | Move the visit from May 14 to May 15 | The countdown follows the selected date. The large widget marks the day in a strip of seven dates. |
| Studio metrics | Switch from Week to Month | Listeners change from 12,480 to 48,612. Choose Downloads as the second metric and compare the two sizes. |

@Image(source: "WidgetStudio.png", alt: "WidgetKit in the Mac playground with the five saved answers, size controls, metric selectors and Save JSON.")

### Build a widget snapshot

Link OpenUIAppleWidgets to your app and widget extension. Decide which fields the widget may show. For a return checklist, the extension only needs the count and total to draw the ring.

```swift
import Foundation
import OpenUIAppleWidgets

func returnSnapshot(checked: [Bool], date: Date) throws -> AnswerEntry {
    let count = checked.filter { $0 }.count
    let visual = AnswerVisual.progress(current: count, total: checked.count)
    try visual.validate()
    return AnswerEntry(
        date: date, title: "Bike return",
        primary: .init(label: "Returned", value: "\(count) of \(checked.count)"),
        visual: visual
    )
}
```

Render `AnswerWidgetView(entry, family: family)` with the widget family from SwiftUI’s environment. If your extension already draws a header, use `AnswerVisualView(entry: entry, visual: entry.visual, family: family, now: Date())` for the content underneath. Omit the visual to display the selected metrics. For a countdown, request a new timeline at the next local midnight.

The [five mappings](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Sources/Playground/WidgetExamples.swift) read named values and table rows from a finished answer. Live answers and edited source use the metric picker because the playground doesn’t know which fields your app wants to share.

Save JSON includes the title, date, selected metrics and any chosen visual. Review the full list or comparison before sharing it. A small widget may hide rows that are still in the file. The Watch sample and Shortcuts read the metrics.

### Test the current answer in Device Hub

Run `./scripts/playground.sh` from the checkout with Xcode selected. Open Print break-even and press Command-R. Type 18 as the quote arrives. When the supplier revises the setup fee, select WidgetKit and choose Selected quote as the primary metric. Click Test in Device Hub, pick an iPhone, iPad or Apple Watch, then click Run. Look for $63 on the selected simulator.

The playground builds and installs OpenUI Preview using Xcode’s simulator tools. If [Device Hub](https://developer.apple.com/documentation/xcode/device-hub) opens on another device, select the simulator you chose. On iPhone or iPad, add OpenUI Preview from the Home Screen widget gallery to try system tinting. Apple Watch opens the snapshot in a watch app. For ActivityKit, choose Show rundown, adjust the delay in AppKit, then open ActivityKit and run on iPhone. Tap Start Live Activity and lock the simulated phone.

The button requires Device Hub and the example sources. Install an iOS 17 or watchOS 10 simulator runtime or newer in Xcode. The simulator receives the title, selected metrics, timestamp and any widget layout data or activity state. Run again after an edit to replace the snapshot. Remove OpenUI Preview from the simulator to delete it.

### Follow one delivery

Choose Delivery run and open AppKit. Mark Café Rosa complete and select ActivityKit. The next stop changes to Bookshop Mitte. Save JSON exports the changing fields of the Live Activity. To try the actual Lock Screen, run the [iPhone example](https://github.com/ahmedfahim21/OpenUIApple/tree/main/Examples/Delivery).

@Image(source: "LivePreview.png", alt: "Live Activity content preview before the first stop, showing Café Rosa and zero of four deliveries.")

### Verify the time before inviting people

Open Meeting planner, change the London hour, then select EventKit and choose a date. The draft calculates the local times for that date, including the weeks when the US and Europe change clocks on different days. Save the .ics file to review it in Calendar. No invitation is sent.

@Image(source: "Calendar.png", alt: "An unsaved meeting draft with times for London, Berlin, New York and Kolkata and a Save .ics button.")

### Compare costs and quantities

Open Venue capacity, change the walk-in count and select Charts. Compare confirmed guests, walk-ins and crew. In Catering order, switch between Count and Total (USD) to compare the share of meals with the share of the bill. Use the share menu to export the underlying table for Numbers. Charts treats the first column as labels and offers columns that contain numbers throughout.

@Image(source: "Plot.png", alt: "A chart generated from the Venue capacity table compares confirmed guests, walk-ins and crew.")

### Review the file you will send

Open Freelance invoice in Quick Look to review the line items before sending it. Choose Edit in PDFKit to change the design hours.

In Bike return, check Helmet returned and choose Apply Changes. After the refund changes from $55 to $75, select Quick Look to review the resulting receipt. Use PDFKit when you want to edit fields and Quick Look to see the file as the system displays it.

@Image(source: "FilePreview.png", alt: "A Quick Look preview of a generated invoice with the line items, tax and payment status.")

## Next steps

See <doc:Streaming> to replace the local chunks with a network response, or open Lease review in <doc:Examples> to see an existing PDF annotated.

# ``OpenUIApple``

A native AppKit renderer for streamed OpenUI Lang. Install the Swift package in a Mac app and reuse the answer in maps, PDFs, widgets and Live Activities.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

### Watch the renderer

In this one-minute recording, a saved answer streams into AppKit, a widget picks up two metrics, and a PDF edit changes the original order. The playground drives the controls with a script so you can follow the values. The examples run locally without a model key.

@Video(source: "Renderer.mp4", poster: "RendererPoster.png", alt: "Podcast metrics appear as the answer streams. Changing lunch quantities in PDFKit updates the AppKit total. A Kyoto budget shows the Lang source and controls together.")

Run `swift run Playground` in the repository, choose Studio metrics and press Command-R to replay it. Switch Week to Month. The listener count should change from 12,480 to 48,612.

### From a route to the next stop

A dispatcher asks for the order of four Berlin deliveries. The Mac needs a route and drive times. At the first door the driver needs one thing, the next address. Open Delivery run in <doc:Examples> to see how a checkbox changes the remaining parcels and next customer.

@Image(source: "DeliveryLive.png", alt: "An iMac frame shows the playground’s Berlin route. An iPhone simulator Lock Screen shows Bookshop Mitte as the next delivery.")

The desktop map uses MapKit directions. The iPhone demo uses the same four sample stops locally. The device frames contain actual captures. Your app supplies any synchronization between them.

Start with <doc:GettingStarted> for the Mac renderer, browse <doc:Examples> for all 20 programs or jump to <doc:OpenUIApple#Where-the-answer-can-go> for the iPhone demo and device gallery.

## Change an answer without another request

“What would an extra night in Kyoto cost?” A travel app could answer with a number. Give the traveler a stepper for nights and a switch for the rail pass, and they can try several plans while the original question is still fresh.

@Image(source: "Travel.png", alt: "A $565 Kyoto estimate in the optional playground. The inspector shows the request, the program and the values behind the controls.")

Four nights at $120 plus an $85 pass cost $565. Increase the stay to five nights and the total becomes $685. Turn off the pass and it falls to $600. Each edit updates the bars and the total on the Mac, without another model request.

## How an answer becomes an interface

Your app tells the model which components it can use. The model returns a short text program in OpenUI Lang. The program describes the controls, their values and the relationships between them. In the travel example, the total depends on three values the traveler can change.

@Image(source: "AnswerFlow.svg", alt: "AppleDocument receives OpenUI Lang and combines it with local edits for AppKit controls, MapKit locations and PDFKit forms.")

Keep one ``AppleDocument`` for each answer. As text arrives, it resolves the parts it understands and tells the view what changed. A traveler can adjust the number of nights before the cost chart arrives. The chart reads the updated value when it appears.

The document belongs to your app. You decide where to display it, which data to provide and whether a button can request an external action. A sign-up sheet can become a PDF with a signature field. A lease can come back with its risky clauses highlighted. A list of museum stops can become a walking route from Apple Maps.

## Choose a starting point

- Explore an answer. Open <doc:Examples> to try 20 everyday requests, such as an invoice with a PAID stamp, a lease review or a delivery run with drive times, with the programs and native controls they produce. The sample Mac app replays saved responses without credentials.
- Build a view. Follow <doc:GettingStarted> to install the package and show an interactive checklist in AppKit or SwiftUI.
- Connect a model. Use <doc:Components> to choose the right signatures, then follow <doc:Streaming> to deliver text and preserve edits.

## Conformance

Run `swift test --filter ConformanceTests` to check the pinned OpenUI Lang 1.0 fixtures. All 59 program cases and all 12 interaction cases pass. The latter use native controls to check state changes, events and tool calls. These counts describe the fixture suite, which uses its own schema. See <doc:Components> for the Apple catalog.

The Swift parser validates action unions more strictly than the reference fixtures. When loading a schema with an ActionExpression union, the renderer also permits a list as inert data. Only an executable action plan enables a button. A regression test verifies that pressing a button with a plain list cannot change state or dispatch a host event.

## Measure streaming

Run `OPENUI_BENCH=1 swift test -c release --filter StreamingTests` on a Mac. The test pushes a heading followed by order updates in 64-character chunks. Each push includes parsing, view reconciliation and layout in a 760 × 600 offscreen window. The clock starts after document and window setup. It excludes model latency, transport and screen presentation.

| Native rows | Bytes | First populated layout, p50 | Per chunk, p95 | Full replay, p50 |
| --- | --- | --- | --- | --- |
| 13 | 668 | 1.38 ms | 1.38 ms | 6.19 ms |
| 101 | 5,511 | 1.28 ms | 10.90 ms | 343.00 ms |

One Apple M4 running macOS 26.7.3, one warm-up and ten measured runs per size. The test reports nearest-rank percentiles. Peak resident memory for the entire test process reached 98 MiB after the smaller workload and 126 MiB after the larger one. Those are cumulative high-water marks. The two workloads use text rows, so measure maps and charts separately in your own app.

The same suite checks keyboard focus, selection, navigation to a late-arriving field and recovery after a disconnected stream. See <doc:Streaming> for the host-side recovery steps.

## Where the answer can go

### Run a Live Activity

Watch the route progress from the first stop to the last in this silent iPhone simulator recording. The map marks each delivery as complete and the button advances to the next address.

@Video(source: "Delivery.mp4", poster: "DeliveryPoster.png", alt: "The driver starts the route and completes all four deliveries in order.")

@Image(source: "RunActivity.png", alt: "The iPhone checklist after completing Café Rosa and the Live Activity displaying Bookshop Mitte, one of four stops complete.")

1. Create an iOS 17 or later SwiftUI app and a Widget Extension in Xcode. Add the [Swift package](https://github.com/ahmedfahim21/OpenUIApple) on main and link only the OpenUIAppleWidgets product to both targets.
2. Replace the app entry point with [Demo.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Demo.swift). Replace the extension’s generated widget and bundle with [Extension.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Extension.swift). Each target needs exactly one entry point.
3. Set Supports Live Activities (NSSupportsLiveActivities) to YES in the app’s Info settings. Run on an iPhone simulator with Dynamic Island. Choose Start delivery run and then Complete Café Rosa. Lock the simulator and allow Live Activities when prompted. You should see Bookshop Mitte and 1/4. Finish all four stops or choose End early to dismiss the activity.

Use a [Live Activity](https://developer.apple.com/documentation/activitykit) for a task with an end. The app starts and updates the activity. The extension renders AnswerLiveActivity on the Lock Screen and in Dynamic Island. Keep sensitive delivery details off public screens.

### Save two numbers from a dashboard

@Image(source: "StudioMac.png", alt: "The Studio metrics playground displays plays, listening goals and top episodes inside a MacBook frame.")

A producer comparing episodes needs the full chart. Between recordings, listener and download counts are enough. Change the reporting period in Studio metrics, then read the selected values from the settled document.

```swift
let entry = try document.widgetEntry(
    title: "Listening room", primary: "Listeners", secondary: "Downloads"
)
let data = try JSONEncoder().encode(entry)
```

@Image(source: "Wrist.png", alt: "The widget view and Apple Watch simulator both show 12,480 listeners and 4,286 downloads.")

The medium widget and the Watch app both read the same week entry. The small layout keeps the primary metric. The medium layout adds the second. An unfinished answer, a failed query or a missing or ambiguous label throws an error. Keep the last approved entry while the next answer streams.

In your Mac app, write the encoded entry atomically to your shared App Group after approval and ask WidgetCenter to reload your widget kind. Implement AnswerTimelineProvider in the extension and register AnswerWidget with that provider. The [sample provider](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Extension.swift) uses fixed example data. Replace it with your shared storage. A separate device needs your own transport.

The widget product builds independently of AppKit. It targets macOS 14, iOS 17, watchOS 10 and visionOS 26 or later. The Watch configuration uses the rectangular accessory family. Apple also makes eligible small iPhone widgets available in [StandBy and CarPlay](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget). We checked the extension against the SDKs. The Watch app was verified in the watchOS simulator. The complication, Vision Pro and CarPlay still need device testing.

### Take a snapshot to Apple Watch

1. In the Mac playground, open Studio metrics, choose WidgetKit and select Downloads as the secondary metric. Choose Save JSON. You can also run `swift run Playground --examples` to generate the pictured entry at `.build/gallery/Widget.json`.
2. In Xcode, create a watchOS app and add OpenUIAppleWidgets to its target. Replace the app entry point with [Listening.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Watch/Listening.swift). Add Widget.json to the target’s Copy Bundle Resources.
3. Run it in the Watch simulator. The watch reads a bundled file. To see a different answer, replace the file and rebuild. For ongoing delivery, an iPhone companion can forward updated entries with [Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity).

### Take the Kyoto itinerary offline

@Image(source: "KyotoDevices.png", alt: "A Kyoto weekend itinerary with its route map in PDFKit on MacBook and Quick Look on iPhone.")

Open [Kyoto weekend](https://ahmedfahim21.github.io/OpenUIApple/kyoto.pdf). The map travels with the file. In your app, wait for directions to finish, call ``AppleDocument/snapshotMaps()``, then create the PDF. The traveler can reopen the saved copy without another route request.

### Compare apartments and review a lease

@Image(source: "RentalDevices.png", alt: "A Studio Display frame shows the Amsterdam shortlist. An iPad Pro simulator shows highlighted clauses in a sample lease.")

Apartment shortlist and Lease review are separate playground examples. In the [sample lease](https://ahmedfahim21.github.io/OpenUIApple/lease.pdf), the highlights stay attached to their original sentences. Freeze the reviewed PDF after the person has checked the annotations. ShareLink can send the same bytes that an App Intent returns as a file.

```swift
let file = try AnswerPDF(reviewedPDF, filename: "Lease.pdf")
let saved = try file.write(to: selectedURL)
let shortcutOutput = file.intentFile
let item = saved.searchableItem(id: recordID, domain: "leases", title: "Lease")
```

Pass the saved item to Quick Look. Your app chooses whether to submit the metadata to Core Spotlight and removes the item when the record is deleted. The metadata contains the title you supply. The library never submits the lease text to Spotlight.

### Check a receipt on iPad mini

@Image(source: "OfficeDevices.png", alt: "Quick Look on iPad mini displays the Mumbai expense breakdown. The iPhone shows an itemized invoice.")

Open the [expense report](https://ahmedfahim21.github.io/OpenUIApple/expense.pdf) or [freelance invoice](https://ahmedfahim21.github.io/OpenUIApple/invoice.pdf). When someone wants the underlying rows, use `try document.tableCSV(at: 0)` and save the data as a CSV for Numbers. Headers retain their units and quoted fields keep embedded commas.

### Sign up from Safari

@Image(source: "SignupDevices.png", alt: "The Riverside cleanup form open in Safari on iPad and iPhone simulators.")

Open the [volunteer form](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf). The sheet includes shift choices, shirt size and a signature line. Changes in a volunteer’s copy stay separate from the live ``AnswerForm``.

### Offer a destination or a calendar draft

Use `try document.mapItems()` to present the named stops from Delivery run. Ask the person to select a destination before opening Maps. The route geometry stays out of the list.

Meeting planner exposes a London hour. Choose the meeting date in your host and use a named time zone to handle daylight saving changes. The result is an unsaved EventKit event. Your app presents the draft and manages calendar authorization.

```swift
let draft = try document.meetingDraft(
    in: eventStore, title: "Team review", day: selectedDay,
    timeZone: london, hourBinding: "$hour", minutes: 60
)
```

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:Examples>
- <doc:Streaming>
- <doc:Components>

### Display an answer

- ``AppleDocument``
- ``AnswerView``
- ``AnswerMap``
- ``AnswerForm``

### Connect your app

- ``AppleCatalog``
- ``AppleTool``
- ``HostAction``
- ``CustomAction``
- ``NativeComponent``

### Stream from a model

- ``ChatCompletions``
- ``AppleDocument/cloudPrompt``
- ``ModelError``

### Work with Apple frameworks

- ``AnswerPDF``
- ``SavedAnswer``
- ``AppleDocument/widgetEntry(title:primary:secondary:date:)``
- ``AppleDocument/meetingDraft(in:title:day:timeZone:hourBinding:minutes:)``
- ``AppleDocument/tableCSV(at:)``
- ``AppleDocument/mapItems()``
- ``AppleDocument/annotate(_:)``
- ``AppleDocument/snapshotMaps()``
- ``AppleTool/maps()``

### Diagnose problems

- ``Issue``
- ``RegistrationError``

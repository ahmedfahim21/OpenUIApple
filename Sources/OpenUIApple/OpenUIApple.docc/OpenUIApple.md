# ``OpenUIApple``

A native AppKit renderer for streamed OpenUI Lang. Install the Swift package in a Mac app and reuse the answer in maps, PDFs, widgets and Live Activities.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

“How did the podcast do this week?” A producer at their desk wants to compare episodes, check a listening goal and try a different date range. On the way to a recording, they want a glance at the latest numbers.

@Image(source: "ListeningDevices.png", alt: "The Mac displays a weekly podcast dashboard. Its widget and Apple Watch snapshot show 12,480 listeners and 4,286 downloads.")

The model can choose a chart, a period selector and a few metrics as it answers. The producer can change the period while the rest arrives. Your app can then select two values from the finished answer for a widget or Apple Watch. The chart, the full prompt and the rest of the conversation can stay on the Mac.

### What the package adds to a Swift app

Swift and SwiftUI already give you access to Apple’s frameworks. The extra work begins when the interface changes with each question. A request to compare print quotes calls for a quantity field and a break-even calculation. A request to plan deliveries calls for a map and a checklist. Writing a separate screen and export path for every combination gets expensive.

OpenUI Apple shares the language core with the SwiftUI renderer. It keeps the generated controls, bindings and local edits together in one ``AppleDocument``. Your app can embed the AppKit view in SwiftUI, read a table for Charts or make a fillable PDF from the same answer. A PDF edit can flow back through the original bindings and recalculate the Mac total.

@Image(source: "OpenUIAppleArchitecture.png", alt: "OpenUI Lang branches into SwiftUI and AppKit. AppleDocument connects AppKit controls to PDFs, maps, calendar drafts, charts, widgets and Live Activities.")

### Choose what travels with the user

| When someone asks | On the Mac | What they can take with them |
| --- | --- | --- |
| “Can we feed three more people for $450?” | Adjust meal counts and compare the recalculated total with the budget. | A fillable catering order to review in PDFKit and share. |
| “Which stop comes next?” | Inspect the whole route and driving times in MapKit. | The next address and progress in an iPhone Live Activity. |
| “When can London and New York meet?” | Try different hours and check the time zones for the chosen date. | An EventKit draft to review and save as a calendar file. |

The model proposes the interface. Your app decides which actions are available, what leaves the Mac and when to refresh another device. The package supplies native views and exportable values. Your host manages permissions, storage and cross-device delivery.

Start with <doc:GettingStarted>, try the saved requests in <doc:Examples> or jump to <doc:OpenUIApple#Where-the-answer-can-go> for the device examples.

### Watch the renderer

In this one-minute recording, a saved answer streams into AppKit, a widget picks up two metrics, and a PDF edit changes the original order. The playground drives the controls with a script so you can follow the values. The examples run locally without a model key.

@Video(source: "Renderer.mp4", poster: "RendererPoster.png", alt: "Podcast metrics appear as the answer streams. Changing lunch quantities in PDFKit updates the AppKit total. A Kyoto budget shows the Lang source and controls together.")

Run `./scripts/playground.sh` in the repository, choose Studio metrics and press Command-R to replay it. Switch Week to Month. The listener count should change from 12,480 to 48,612.

### From a route to the next stop

A dispatcher asks for the order of four Berlin deliveries. The Mac shows the route and drive times. At the first door, the driver needs only the next address.

@Image(source: "DeliveryLive.png", alt: "The Mac shows the route. A WidgetKit preview shows nine parcels remaining. The iPhone Lock Screen shows Bookshop Mitte with one quarter of the progress ring filled.")

Run `swift run DeliveryBoard` in the repository to open the [Mac example](https://github.com/ahmedfahim21/OpenUIApple/tree/main/Examples/Delivery/Mac). Check Bookshop Mitte. The van now has eight parcels left, and Clinic Prenzlauer Berg is next. The checklist and the map use separate documents so checking a stop leaves the driving route in place. Apple Maps needs internet access.

The floating card is a medium WidgetKit preview rendered from the board’s Stops done and Parcels left metrics. On the right, the iPhone simulator shows the Live Activity on the Lock Screen. The Mac and iPhone samples use the same four stops and keep progress locally. To inspect the underlying language in the playground, open Delivery run in <doc:Examples>.

## Change an answer without another request

Ask “What would an extra night in Kyoto cost?” and get more than a number: a stepper for nights, a switch for the rail pass, and a total that updates as you try plans.

@Image(source: "Travel.png", alt: "A $565 Kyoto estimate in the optional playground. The inspector shows the request, the program and the values behind the controls.")

Four nights at $120 plus an $85 pass is $565. Five nights is $685. Drop the pass and it’s $600. Every edit updates the chart and total on the Mac, with no new model request.

## How an answer becomes an interface

Your app tells the model which components it can use. The model streams back a short OpenUI Lang program: the controls, their values and how they relate.

@Image(source: "AnswerFlow.svg", alt: "AppleDocument receives OpenUI Lang and combines it with local edits for AppKit controls, MapKit locations and PDFKit forms.")

Keep one ``AppleDocument`` per answer. It renders each part as it arrives and keeps the person’s edits, so a traveler can change the nights before the chart appears.

Your app stays in charge: where the answer shows, what data it gets, and which actions a button may take. The same answer can be a sign-up sheet with a signature field, a lease with its risky clauses highlighted, or a walking route from Apple Maps.

## Choose a starting point

- On main. <doc:GettingStarted#Plan-a-workshop> follows a guest count through a seating diagram, fillable PDF, supply order and widget. These additions are unreleased.
- Explore. <doc:Examples> has 35 everyday requests, from an invoice with a PAID stamp to a delivery run with drive times. Replay a saved response or generate one with your model. Map requests need internet access.
- Build. <doc:GettingStarted> installs the package and shows an interactive checklist in AppKit or SwiftUI.
- Connect a model. Stream with ``ChatCompletions`` from OpenUI Cloud or any OpenAI-compatible endpoint. <doc:Components> lists the signatures; <doc:Streaming> covers delivery and edits.
- Go beyond the Mac. <doc:OpenUIApple#Where-the-answer-can-go> runs a Live Activity, saves a widget snapshot for Apple Watch and shares PDFs with iPhone and iPad.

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

### Use an answer in Shortcuts

A delivery app may need the whole route on the Mac and just one address on an iPhone. The [sample App Intents](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Simulator/Shortcuts.swift) read an `AnswerEntry` and expose two actions. Read Saved Answer returns the title and selected metrics as text and a dialog. Get Primary Metric returns just the first value as text, ready for the next Shortcuts action.

@Image(source: "IntentPair.png", alt: "The iPhone simulator shows Bookshop Mitte as the next stop. Shortcuts lists Read Saved Answer and Get Primary Metric under OpenUI Preview.")

#### Read the next stop aloud

1. Run `./scripts/playground.sh`, choose AppKit and open Delivery run. Mark Café Rosa complete. This example uses Apple Maps and needs internet access.
2. Select WidgetKit. Set the title to Van 2, choose Next stop as primary and Stops done as secondary. Choose Test in Device Hub and run on an iPhone simulator.
3. Tap OpenUI Preview shortcuts in the installed app. Read Saved Answer returns “Van 2. Next stop: Bookshop Mitte. Stops done: 1 of 4”.
4. For a shorter announcement, create a shortcut with Get Primary Metric followed by Speak Text. Use the first action’s result as the text. The only words passed to the speech action are “Bookshop Mitte”.

#### Check a quote against a budget

Replay Print break-even and enter 18 posters. After the price update, select WidgetKit, set Selected quote as primary and run on the same iPhone simulator. Get Primary Metric now returns “$63”.

In Shortcuts, follow Get Primary Metric with Get Numbers from Input. Add an If action that compares the number with 70. Use Show Result to display “Over budget” above 70 and “Within budget” otherwise. This recipe assumes the sample’s single whole-dollar value. For production currency comparisons, expose an amount and currency from your data model instead of parsing display text.

#### Integrate with your own app

Add the sample intents to your iOS app target and link OpenUIAppleWidgets. The example loads Widget.json from the bundle. Running the playground again replaces that snapshot. For live data, replace `SavedAnswer.load()` with a read from your app’s approved storage. The actions run without opening the app, so limit the returned data to what the user intends to share with Shortcuts. See Apple’s [AppShortcutsProvider](https://developer.apple.com/documentation/appintents/appshortcutsprovider) for registration.

### Run a Live Activity

A silent iPhone simulator recording of the route from first stop to last. Each delivery is marked complete and the button moves to the next address.

@Video(source: "Delivery.mp4", poster: "DeliveryPoster.png", alt: "The driver starts the route and completes all four deliveries in order.")

@Image(source: "RunActivity.png", alt: "The iPhone checklist after completing Café Rosa and the Live Activity displaying Bookshop Mitte, one of four stops complete.")

1. Create an iOS 17 or later SwiftUI app and a Widget Extension in Xcode. Add the [Swift package](https://github.com/ahmedfahim21/OpenUIApple) starting at version 1.0.0 and link only the OpenUIAppleWidgets product to both targets.
2. Replace the app entry point with [Demo.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Demo.swift). Replace the extension’s generated widget and bundle with [Extension.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Extension.swift). Each target needs exactly one entry point.
3. Set Supports Live Activities (NSSupportsLiveActivities) to YES in the app’s Info settings. Run on an iPhone simulator with Dynamic Island. Choose Start delivery run and then Complete Café Rosa. Lock the simulator and allow Live Activities when prompted. You should see Bookshop Mitte and 1/4. Finish all four stops or choose End early to dismiss the activity.

For measurable work, pass a fraction from zero to one as `progress` in `AnswerActivityState`. The ring displays the fraction while the compact label shows the exact count. For an open-ended task, omit the fraction and the detail appears below the value. Existing snapshots without a progress field still decode.

Use a [Live Activity](https://developer.apple.com/documentation/activitykit) for a task with an end. The app starts and updates the activity. The extension renders AnswerLiveActivity on the Lock Screen and in Dynamic Island. Keep sensitive delivery details off public screens.

### Save two numbers from a dashboard

@Image(source: "StudioMac.png", alt: "The Studio metrics playground displays plays, listening goals and top episodes inside a MacBook frame.")

A producer comparing episodes needs the full chart. Between recordings, two counts are enough. Change the period in Studio metrics, then read the chosen values from the settled document.

```swift
let entry = try document.widgetEntry(
    title: "Listening room", primary: "Listeners", secondary: "Downloads"
)
let data = try JSONEncoder().encode(entry)
```

@Image(source: "Wrist.png", alt: "The widget view and Apple Watch simulator both show 12,480 listeners and 4,286 downloads.")

The medium widget and the Watch app both read the same week entry. The small layout keeps the primary metric. The medium layout adds the second. An unfinished answer, a failed query or a missing or ambiguous label throws an error. Keep the last approved entry while the next answer streams.

In your Mac app, write the encoded entry atomically to your shared App Group after approval and ask WidgetCenter to reload your widget kind. Implement AnswerTimelineProvider in the extension and register AnswerWidget with that provider. The [sample provider](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Delivery/Extension.swift) uses fixed example data. Replace it with your shared storage. A separate device needs your own transport.

For a checklist, pass the number of completed items and the total to a progress ring. For a seating plan, compare groups with bars. <doc:GettingStarted#Choose-a-widget-layout> walks through five editable examples across four widget sizes.

The widget product builds independently of AppKit. It targets macOS 14, iOS 17, watchOS 10 and visionOS 26 or later. The Watch configuration uses the rectangular accessory family. Apple also makes eligible small iPhone widgets available in [StandBy and CarPlay](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget). We checked the extension against the SDKs. The Watch app was verified in the watchOS simulator. The complication, Vision Pro and CarPlay still need device testing.

### Take a snapshot to Apple Watch

1. In the Mac playground, open Studio metrics, choose WidgetKit and select Downloads as the secondary metric. Choose Save JSON. You can also run `./scripts/playground.sh --examples` to generate the pictured entry at `.build/gallery/Widget.json`.
2. In Xcode, create a watchOS app and add OpenUIAppleWidgets to its target. Replace the app entry point with [Listening.swift](https://github.com/ahmedfahim21/OpenUIApple/blob/main/Examples/Watch/Listening.swift). Add Widget.json to the target’s Copy Bundle Resources.
3. Run it in the Watch simulator. The watch reads a bundled file. To see a different answer, replace the file and rebuild. For ongoing delivery, an iPhone companion can forward updated entries with [Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity).

### Take the Kyoto itinerary offline

@Image(source: "KyotoDevices.png", alt: "A Kyoto weekend itinerary with its route map in PDFKit on MacBook and Quick Look on iPhone.")

Open [Kyoto weekend](https://ahmedfahim21.github.io/OpenUIApple/kyoto.pdf). The map travels with the file. Wait for directions, call ``AppleDocument/snapshotMaps()``, then create the PDF. The saved copy reopens with no new route request.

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

Open the [volunteer form](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf): shift choices, shirt size and a signature line, in Safari with no app. A volunteer’s copy stays separate from the live ``AnswerForm``.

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

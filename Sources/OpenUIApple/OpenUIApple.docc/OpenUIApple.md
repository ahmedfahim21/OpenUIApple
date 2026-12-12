# ``OpenUIApple``

A Swift package for rendering streamed OpenUI Lang in macOS apps with AppKit, MapKit and PDFKit.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

A visitor can start typing a name while the rest of a registration form streams in. They can review the form in PDFKit, apply a correction to the live summary and send a copy that someone else can edit in Preview.

An ``AppleDocument`` holds the incoming OpenUI Lang program and the visitor’s edits. Your Mac app can show it in an ``AnswerView``, draw its locations in an ``AnswerMap`` or call ``AppleDocument/pdf()`` to create a fillable copy. Each uses the same values. You only request the answer once.

## From a question to a control

“Four nights in Kyoto at $120 a night, plus an $85 rail pass. What if we stay longer?”

The first answer is $565. The useful part is the next decision. A stepper lets the traveler add a night and a switch lets them drop the pass. The total and bars update locally, even if the connection closes. A request for a walking tour can use the same renderer to show a list and MapKit pins instead.

See <doc:Examples> for the requests, runnable responses and expected results. Your model supplies the OpenUI Lang program. Your app supplies trusted data and decides which actions are available.

## Install with Swift Package Manager

In Xcode, choose File → Add Package Dependencies, paste the repository URL and select the main branch. Add the OpenUIApple product to your app target. Use macOS 14 or later and Swift 6.4 with Xcode 27.

```
https://github.com/ahmedfahim21/OpenUIApple.git
```

For a package, add the following entries to the dependencies of your package and target respectively.

```swift
.package(url: "https://github.com/ahmedfahim21/OpenUIApple.git", branch: "main")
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

Open Registration form in the playground and switch to PDFKit. Change Kai to Mira and choose Apply Changes. The AppKit form and its summary now show Mira. Clear the name in the PDF and try again. Validation keeps the previous answer intact.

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

In <doc:Examples>, try Registration form. Choose Saturday, check Bring a guest and export the PDF. Open it in Preview and change the name. The exported fields are independent of the live window.

Call this function from your save command with the controller’s current document and the URL the person chose.

```swift
import PDFKit

@MainActor
func saveForm(_ document: AppleDocument, to url: URL) throws {
    let pdf = try document.pdf()
    guard pdf.write(to: url) else { throw CocoaError(.fileWriteUnknown) }
}
```

Text inputs, checkboxes and selections remain editable. Charts and tables become text, map pins become coordinates and action buttons stay in the app. [Open the sample registration PDF](https://ahmedfahim21.github.io/OpenUIApple/registration.pdf).

## Connect a backend

Use the [component spec](https://ahmedfahim21.github.io/OpenUIApple/openui-spec.json) with the official TypeScript prompt generator, or use the [model prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) directly. Export ``AppleDocument/specJSON`` instead when you register custom components. Keep the order of the properties intact.

```typescript
import { readFileSync } from "node:fs";
import { generateSystemPrompt } from "@openuidev/lang-core";

const library = JSON.parse(readFileSync("openui-spec.json", "utf8"));
const systemPrompt = generateSystemPrompt({ library });
```

## Choose which actions to handle

Buttons can update the local store with `@Set` and `@Reset`. To request a follow-up or open a link, register a handler. Your app decides whether to act on the request. No link opens automatically. Use an allowlist before presenting URLs. Only explicitly registered tools can execute.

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

## Connect data and actions

Register typed operations using ``AppleTool``. A query runs after the stream finishes, then again when its inputs change. The host decides how to contact a service. The playground’s Print quote example uses in-memory handlers.

A mutation needs an explicit button press. Use `@Run` with a named mutation. Later steps wait for success. The renderer never automatically retries a write. Authorize every request in the host and confirm any irreversible operation. Cancelling the document cannot undo a completed server operation.

Read ``AppleDocument/pendingTools`` to show progress and ``AppleDocument/toolFailures`` to offer retry. A document accepts up to 32 tool statements. Refresh intervals are bounded to one second through one day. Reset cancels outstanding work.

## Where the answer can go

The library runs on macOS 14 and later. A file, a shared window and a companion app each let someone use an answer in a different way.

### Fill in a registration on iPad

Send the [sample form](https://ahmedfahim21.github.io/OpenUIApple/registration.pdf) to a visitor. They can use [Preview on iPad](https://support.apple.com/guide/ipad/ipadee2d1363/ipados) to complete the fields and add a signature with Apple Pencil. The result is a separate file. Only edits made in your live ``AnswerForm`` can flow back through ``AnswerForm/apply()``.

### Compare a budget on Apple TV

In Travel budget, close the inspector and [share the Mac window over AirPlay](https://support.apple.com/guide/mac-help/mchld7e543a0/mac). One person changes the number of nights on the Mac while everyone sees the updated total on the TV. The controls run on the Mac.

### Review a dashboard on Apple Vision Pro

Use [Mac Virtual Display](https://support.apple.com/118521) to keep Studio metrics visible beside a planning document. The Mac continues rendering the answer. A native spatial interface would require a visionOS target.

### Take one task to Apple Watch

A companion app could show “Confirm the ryokan” from Trip checklist. Read the `$hotel` binding from ``AppleDocument/state`` in the Mac app, sync that value through your own service and have your iPhone app send the task through [Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity). Your app provides the sync and watchOS view. The package includes neither a Watch target nor a device transport.

## Optional playground

The repository includes a standalone Mac app with eight examples. Only the OpenUIApple library belongs in your target.

@Image(source: "Studio.png", alt: "The Mac playground showing podcast metrics for the selected week.")

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
swift run Playground
```

Choose Studio metrics and switch from Week to Month. Drag the slider and watch the gauge update. Press Replay to stream the example again. Press Command-I to inspect the source and live state.

The playground streams local example programs. No model key is required. Map tiles need an internet connection.

## Topics

### Work with tools

- ``AppleTool``
- ``AppleDocument/init(components:tools:onAction:)``
- ``AppleDocument/retryQueries()``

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
- ``AppleDocument/makeForm()``
- ``AnswerForm``

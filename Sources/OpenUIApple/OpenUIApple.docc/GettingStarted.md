# Build your first answer

Add an interactive checklist to an existing Mac app, then reuse the same controller in SwiftUI.

## What you’ll build

Start with a local response so you can see how the pieces fit together before connecting a model. The window displays a heading and a checkbox labeled “Pack charger.” You can check it immediately. When you switch to a network response, the view and its event handling stay the same.

There are two objects to keep alive. The document holds the answer and the changes someone makes. The view owns the AppKit controls. The controller connects them and decides when a new answer begins.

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

Choose PDFKit in the playground and open Registration form. Change Kai to Mira and choose Apply Changes. The AppKit form and its summary now show Mira. Clear the name in the PDF and try again. Validation keeps the previous answer intact.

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

The repository includes a standalone Mac app with 14 examples, from a freelance invoice to a delivery run. Only the OpenUIApple library belongs in your target.

@Image(source: "Studio.png", alt: "The Mac playground showing podcast metrics for the selected week.")

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
swift run Playground
```

Choose Freelance invoice and raise the design hours. The line, subtotal and VAT update together. Choose Copy summary and paste it anywhere. Press Command-R to stream the example again and Command-I to inspect the source, the live state and the last host event.

The playground streams local example programs. No model key is required. Map tiles need an internet connection.

## Next steps

See <doc:Streaming> to replace the local chunks with a network response, or open Freelance invoice in <doc:Examples> to test a fillable document.

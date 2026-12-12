# Streaming, bindings and recovery

Deliver partial answers, validate input and recover from interrupted connections.

## What happens during a stream

Consider the volunteer sign-up. A volunteer picks a shift while the signature pad and the submit button are still arriving. The renderer needs both the partial program and the current selection. Keeping one document lets an edit made between chunks survive the next render.

@Image(source: "AnswerFlow.svg", alt: "Text arrives in chunks. One document supplies controls, places and editable fields.")

The first line can refer to components the model has yet to describe. When a later line defines one of those components, the view can place it next to the controls already on screen. The same logic works when the network splits a word or a quoted label across chunks.

## Stream a response

Pass decoded OpenUI Lang text to ``AppleDocument/consume(_:)``. Strip transport headers and SSE framing before yielding chunks. The document updates on the main actor.

```swift
import OpenUIApple

@MainActor
func render(_ chunks: AsyncThrowingStream<String, Error>, into model: AppleDocument) async throws {
    model.reset()
    try await model.consume(chunks)
    for issue in model.errors { print(issue) }
}
```

## Handle cancellation

Cancel the consuming task when the host closes the view. Transport errors propagate to the caller and the partial render remains visible. Reset before starting over. Never replay cumulative text into an incremental stream.

## Validate user input

Bind an input to a declared string. The optional rules object uses OpenUILang validators. Try required, email, minLength or maxLength. Invalid input appears inline and in ``AppleDocument/errors`` after the stream ends.

```
$email = ""
root = Input("Email", $email, {required: true, email: true})
```

## Preserve state

Use the same variable in multiple controls to synchronize them. A declaration fills a pristine value while explicit edits win over later defaults. A control without a binding keeps its own value under its statement name, so it survives later chunks and edits that leave the statement in place.

```
$count = 0
root = Card([meter, add, clear])
meter = Progress($count)
add = Button("Add ten", @Set($count, $count < 100 ? $count + 10 : 100))
clear = Button("Reset", @Reset($count))
```

## Apply an edit from the model

A follow-up such as “add a cleaning fee” does not need a new answer. Ask the model for only the statements that change and pass them to ``AppleDocument/applyPatch(_:)``. A statement with a new value replaces the old one, a new name is added and `name = null` removes a statement. Values the person already entered stay in place, and so do the controls showing them.

```
cleaning = Checkbox("Professional cleaning · $120", $cleaning)
$cleaning = false
rooms = Form([walls, carpet, keys, kitchen, cleaning])
```

Patches use the same merge as the reference implementation, so a backend that already produces OpenUI Lang edits works unchanged.

## Respond to buttons

Buttons run `@Set`, `@Reset` and `@Run` locally. Every other step becomes a ``HostAction`` delivered to the handler you pass to the document. Each event carries the step in ``HostAction/request`` and, as the OpenUI Lang specification requires, the name and values of the form the button belongs to. Give a `Form` a name to group its fields. ``HostAction/json`` holds the event in the shape the specification defines, ready to send back to your server.

```swift
let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text to the clipboard")
let model = try AppleDocument(components: [], tools: [], actions: [copy]) { event in
    switch event.request {
    case .custom("CopyToClipboard", let params):
        copyText(from: params)
    case .continueConversation(let message, _):
        send(message, form: event.formStateJSON)
    case .openURL(let url):
        review(url)
    case .custom:
        break
    }
}
```

Register a ``CustomAction`` for each step your app performs, such as copying text or adding a calendar event. The document describes the action to the model in ``AppleDocument/prompt`` and rejects steps nobody registered.

## Diagnose incomplete answers

Inspect ``AppleDocument/issues`` after the final chunk. Each ``Issue`` has the specification’s error code, such as `unknown-component` or `tool-not-found`, and the statement it belongs to. ``AppleDocument/errors`` gives the same list as readable lines. Check unresolved references, field types and table widths. The renderer limits each tree to 512 leaf controls and 1,024 total nodes. Register typed query and mutation handlers with ``AppleTool``. Inspect pendingTools and toolFailures, and call retryQueries() to retry reads. Writes require a new press. By default only local @Set and @Reset plans run. Register a host handler to receive @OpenUrl and @ToAssistant events.

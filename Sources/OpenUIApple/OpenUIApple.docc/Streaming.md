# Streaming, bindings and recovery

Deliver partial answers, validate input and recover from interrupted connections.

## What happens during a stream

Consider the trip checklist. A traveler checks Book the train while the hotel and packing controls are still arriving. The renderer needs both the partial program and the current selection. Keeping one document lets an edit made between chunks survive the next render.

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

Use the same variable in multiple controls to synchronize them. A declaration fills a pristine value while explicit edits win over later defaults. Literal inputs have local state tied to the control path. Changes to the program structure can change that path.

```
$count = 0
root = Card([meter, add, clear])
meter = Progress($count)
add = Button("Add ten", @Set($count, $count < 100 ? $count + 10 : 100))
clear = Button("Reset", @Reset($count))
```

## Diagnose incomplete answers

Inspect ``AppleDocument/errors`` after the final chunk. Check unresolved references, field types and table widths. The renderer limits each tree to 512 leaf controls and 1,024 total nodes. Register typed query and mutation handlers with ``AppleTool``. Inspect pendingTools and toolFailures, and call retryQueries() to retry reads. Writes require a new press. By default only local @Set and @Reset plans run. Register a host handler to receive @OpenUrl and @ToAssistant events.

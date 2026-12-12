import {readFileSync, writeFileSync} from 'node:fs'

const catalog = "Sources/OpenUIApple/OpenUIApple.docc"
const examples: {title: string, source: string}[] = JSON.parse(readFileSync(".build/gallery/examples.js", "utf8").split("const examples = ")[1])
const prompt = readFileSync(".build/gallery/prompt.txt","utf8")
const hints: Record<string,string> = {
  "Print quote": "Change the quantity to run a local price query. Press Save quote to run a mutation and display the saved amount. This example never places an order.",
  "Studio metrics": "Change the reporting period to update all three metrics, the sparkline and the episode rankings. Drag the slider to test the gauge.",
  "Travel budget": "Adjust the rate and number of nights. Toggle the rail pass and compare the computed cost with the individual bars.",
  "Trip checklist": "Toggle a task while the later statements stream. Restore defaults returns all three fields to their declared values.",
  "Registration form": "Choose Saturday and check Bring a guest. Switch to PDFKit and export. Open the file in Preview, change the name and compare it with the original window. Only the PDF changes.",
  "Monthly budget": "Click a column heading to sort. Search for Food to narrow the visible rows. Search and sorting affect only the native table.",
  "Walking tour": "Select MapKit to see the stops together. Lines connect supplied coordinates directly. They do not describe a walking route.",
  "Study card": "Reveal the answer and inspect the Boolean state. The same button can hide the answer again."
}
const fence = (text:string) => "```\n"+text+"\n```"
const write = (name:string, text:string) => writeFileSync(catalog+"/"+name+".md", text+"\n")
const sections = examples.map(({title,source},index)=>{
  if (!hints[title]) throw Error("Missing example instructions for "+title)
  const image = title === "Walking tour" ? "" : '@Image(source: "example-'+index+'.png", alt: "'+title+' in AppKit.")\n\n'
  const pdf = title === "Registration form" ? "[Download the editable PDF](https://ahmedfahim21.github.io/OpenUIApple/registration.pdf)\n\n" : ""
  return "## "+title+"\n\n"+hints[title]+"\n\n"+image+pdf+fence(source)
})
write("Examples", "# Explore the playground\n\nRun eight examples in AppKit, then inspect their data and export the result.\n\n"+sections.join("\n\n"))
const signatures = prompt.split("\n").filter(line=>line.includes(" — "))
write("Components", "# Component reference\n\nUse these "+signatures.length+" signatures in your OpenUI Lang program. Arguments are positional.\n\n"+signatures.map(line=>{
  const [signature, description] = line.split(" — ")
  return "## "+signature.split("(")[0]+"\n\n"+description+".\n\n"+fence(signature)
}).join("\n\n")+"\n\nUse the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.")
write("Streaming", [
  "# Streaming, bindings and recovery",
  "Deliver partial answers, validate input and recover from interrupted connections.",
  "## Stream a response",
  "Pass decoded OpenUI Lang text to ``AppleDocument/consume(_:)``. Strip transport headers and SSE framing before yielding chunks. The document updates on the main actor.",
  "```swift\nimport OpenUIApple\n\n@MainActor\nfunc render(_ chunks: AsyncThrowingStream<String, Error>, into model: AppleDocument) async throws {\n    model.reset()\n    try await model.consume(chunks)\n    for issue in model.errors { print(issue) }\n}\n```",
  "## Handle cancellation",
  "Cancel the consuming task when the host closes the view. Transport errors propagate to the caller and the partial render remains visible. Reset before starting over. Never replay cumulative text into an incremental stream.",
  "## Validate user input",
  "Bind an input to a declared string. The optional rules object uses OpenUILang validators. Try required, email, minLength or maxLength. Invalid input appears inline and in ``AppleDocument/errors`` after the stream ends.",
  fence('$email = ""\nroot = Input("Email", $email, {required: true, email: true})'),
  "## Preserve state",
  "Use the same variable in multiple controls to synchronize them. A declaration fills a pristine value while explicit edits win over later defaults. Literal inputs have local state tied to the control path. Changes to the program structure can change that path.",
  fence('$count = 0\nroot = Card([meter, add, clear])\nmeter = Progress($count)\nadd = Button("Add ten", @Set($count, $count < 100 ? $count + 10 : 100))\nclear = Button("Reset", @Reset($count))'),
  "## Diagnose incomplete answers",
  "Inspect ``AppleDocument/errors`` after the final chunk. Check unresolved references, field types and table widths. The renderer limits each tree to 512 leaf controls and 1,024 total nodes. Register typed query and mutation handlers with \x60\x60AppleTool\x60\x60. Inspect pendingTools and toolFailures, and call retryQueries() to retry reads. Writes require a new press. By default only local @Set and @Reset plans run. Register a host handler to receive @OpenUrl and @ToAssistant events."
].join("\n\n"))

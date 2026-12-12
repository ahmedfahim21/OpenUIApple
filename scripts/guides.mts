import {readFileSync, writeFileSync} from 'node:fs'

const catalog = "Sources/OpenUIApple/OpenUIApple.docc"
const examples: {destination: string, title: string, request: string, source: string}[] = JSON.parse(readFileSync(".build/gallery/examples.js", "utf8").split("const examples = ")[1])
const prompt = readFileSync(".build/gallery/prompt.txt","utf8")
const hints: Record<string,string> = {
  "Order planner": "Increase the carton count to four. The order now contains 48 bottles. Turn on express delivery to see the shipping price rise from $32 to $47.",
  "Focus planner": "Choose One hour to split 120 minutes evenly. Drag the slider to change focus time and watch the remaining break time and gauge update together.",
  "Visitor pass": "Fill in a visitor and host, choose the arrival window and issue a badge. Save the document with Command-S so reception can check off the return later.",
  "Gear checkout": "Choose a camera, mark the included accessories and enter a condition note. Apply Changes to verify the values in AppKit.",
  "Event feedback": "Choose a rating and enter feedback. Leave sharing unchecked to see how a saved PDF preserves an opt-in choice.",
  "Bengaluru sights": "Select a pin to identify a landmark. Compare Cubbon Park with Lalbagh using zoom and pan. These independent places have no connecting line.",
  "Tokyo rail stops": "Zoom out to see the three stations. The line shows their order, not the precise railway track.",
  "London parks": "Select a park, then zoom in on Green Park and St James’s Park. Open the inspector to compare the four latitude and longitude pairs.",
  "Print quote": "Change four prints to six. The registered price handler supplies the new $7.50 total. Save quote is a separate action that stores the estimate in memory. The host owns the price calculation and no order is placed.",
  "Studio metrics": "Change the reporting period to update all three metrics, the sparkline and the episode rankings. Drag the slider to test the gauge.",
  "Travel budget": "The renderer turns the assumptions into controls. Increase Nights from four to five and the total moves from $565 to $685. Turn off the rail pass and it drops to $600. The bars and total use the same bindings, so neither edit needs another model call.",
  "Trip checklist": "Toggle a task while the later statements stream. Restore defaults returns all three fields to their declared values.",
  "Registration form": "In PDFKit, choose Saturday. Change the name to Mira and choose Apply Changes. The live summary reads Mira · Saturday. Export a copy for the visitor to complete in Preview. Edits to that file stay in the file.",
  "Monthly budget": "Search the native table for Food. The row shows $380 spent against $400, leaving $20. Clear the search to compare categories again. Filtering leaves the chart and source data intact.",
  "Walking tour": "Switch to MapKit and zoom in on Pont Neuf to see which bank each stop is on. The list and pins come from the same answer. Lines connect supplied coordinates directly. They do not describe a walking route.",
  "Study card": "Reveal the answer and inspect the Boolean state. The same button can hide the answer again."
}
const fence = (text:string) => "```\n"+text+"\n```"
const write = (name:string, text:string) => writeFileSync(catalog+"/"+name+".md", text+"\n")
const sections = examples.map(({title,request,source,destination}, index)=>{
  if (!request.trim() || !hints[title]) throw Error("Missing example instructions for "+title)
  const image = title === "Walking tour"
    ? '@Image(source: "WalkingTour.png", alt: "MapKit showing the Louvre, Pont Neuf and Notre-Dame as three pins along the Seine, with the map examples in the sidebar.")\n\n'
    : title === "Travel budget"
    ? '@Image(source: "Travel.png", alt: "The request and OpenUI Lang source beside a $565 travel estimate with editable nights and rail pass.")\n\n'
    : title === "Studio metrics"
      ? '@Image(source: "Studio.png", alt: "The week view shows 12,480 listeners, listening trends and a goal slider.")\n\n'
      : ""
  const pdf = title === "Registration form" ? "[Download the editable PDF](https://ahmedfahim21.github.io/OpenUIApple/registration.pdf)\n\n" : ""
  const section = examples[index-1]?.destination === destination ? "" : "## "+destination+"\n\n"
  return section+"### "+title+"\n\n“"+request+"”\n\n"+hints[title]+"\n\n"+image+pdf+fence(source)
})
write("Examples", "# Explore the playground\n\nCompare 16 requests with the native interfaces they produce.\n\nEach request below comes with a saved OpenUI Lang response. Run `swift run Playground` in the repository, choose a tab, select an example and press Command-I to compare the request, source and state. Press Command-R to replay the stream. AppKit shows interactive controls, PDFKit lists only fillable documents and MapKit opens directly on the Paris route. Use `swift run Playground --pdfkit` or `swift run Playground --mapkit` to start on a specific tab. Requests and coordinates are local. Map tiles need internet access.\n\nIn your app, give the model ``AppleCatalog/prompt`` and the request on your server, then stream the returned program to ``AppleDocument/consume(_:)``. Give the model verified data for facts such as prices, availability and coordinates.\n\n"+sections.join("\n\n"))
const signatures = prompt.split("\n").filter(line=>line.includes(" — "))
write("Components", "# Component reference\n\nUse these "+signatures.length+" signatures in your OpenUI Lang program. Arguments are positional.\n\n## Choosing a component library\n\nUse the Apple catalog when generating responses. The renderer uses the official OpenUI Lang parser. Component signatures belong to the selected library.\n\nStack supports children, row or column direction and gap. Buttons groups native buttons. TextContent renders selectable plain text in three sizes. Web layout options such as wrap and justify, Markdown styling and Tabs are outside this catalog. Form, Input, Select, Table and BarChart use the Apple signatures below.\n\nTry this program in the inspector. The first text appears before the final statement arrives.\n\n"+fence('$n = 1\nroot = Stack([body, Metric("Copies", $n), actions], "column", "s")\nbody = TextContent("Prints", "large")\nactions = Buttons([Button("Add", @Set($n, $n + 1))], "row")')+"\n\n"+signatures.map(line=>{
  const [signature, description] = line.split(" — ")
  return "## "+signature.split("(")[0]+"\n\n"+description+".\n\n"+fence(signature)
}).join("\n\n")+"\n\nUse the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.")
write("Streaming", [
  "# Streaming, bindings and recovery",
  "Deliver partial answers, validate input and recover from interrupted connections.",
  "## What happens during a stream",
  "Consider the trip checklist. A traveler checks Book the train while the hotel and packing controls are still arriving. The renderer needs both the partial program and the current selection. Keeping one document lets an edit made between chunks survive the next render.",
  '@Image(source: "AnswerFlow.svg", alt: "Text arrives in chunks. One document supplies controls, places and editable fields.")',
  "The first line can refer to components the model has yet to describe. When a later line defines one of those components, the view can place it next to the controls already on screen. The same logic works when the network splits a word or a quoted label across chunks.",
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

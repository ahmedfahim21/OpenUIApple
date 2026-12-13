import {readFileSync, writeFileSync} from 'node:fs'

const catalog = "Sources/OpenUIApple/OpenUIApple.docc"
const examples: {destination: string, title: string, request: string, data: string, hint: string, source: string}[] = JSON.parse(readFileSync(".build/gallery/examples.js", "utf8").split("const examples = ")[1])
const prompt = readFileSync(".build/gallery/prompt.txt","utf8")
const fence = (text:string) => "```\n"+text+"\n```"
const write = (name:string, text:string) => writeFileSync(catalog+"/"+name+".md", text+"\n")
const screenshots: Record<string, [string, string]> = {
  "Studio metrics": ["Studio.png", "The week view shows 12,480 listeners, listening trends and a goal slider."],
  "Travel budget": ["Travel.png", "The request and OpenUI Lang source beside a $565 travel estimate with editable nights and rail pass."],
  "Spending trend": ["Spending.png", "A line chart compares spending to the monthly budget above a breakdown by category."],
  "Bill split": ["Split.png", "Rent and bills split between three roommates with a slider for the larger room."],
  "Subscription audit": ["Subscriptions.png", "A $50 monthly cap, four subscription switches and a plan that updates with each choice."],
  "Meeting planner": ["Meeting.png", "Three local times for the same call and a summary of working hours."],
  "Print quote": ["Print.png", "Four copies cost $5.00. The inspector shows the quantity behind the stepper."],
  "Venue capacity": ["Venue.png", "Seats left and attendance change with walk-ins and crew. A gauge shows the share of the room in use."],
  "Coffee stock": ["Coffee.png", "Three days at 64 cups per day require four whole bags and 192 cups."],
  "Bike return": ["Bike.png", "An unchecked helmet deducts $20 from a $75 deposit. The receipt shows a $55 refund."],
  "Catering order": ["Catering.png", "The lunch order separates quantities and unit costs for the two menus and calculates the remaining budget."],
  "Freelance invoice": ["Invoice.png", "An invoice for Northwind with a VAT checkbox and itemized total."],
  "Lease review": ["Lease.png", "The lease with highlighted clauses and notes in the margin."],
  "Volunteer sign-up": ["Volunteer.png", "Riverside cleanup registration with shift choices, shirt size and a signature line."],
  "Expense report": ["Expense.png", "The Mumbai expense form with receipts and a breakdown by category."],
  "Kyoto trip pack": ["Kyoto.png", "A PDF itinerary with an Apple Maps snapshot, travel times and checklist."],
  "Walking tour": ["ParisWalk.jpg", "The route along the Seine from the Louvre to Notre-Dame via Pont Neuf."],
  "Delivery run": ["Delivery.jpg", "Berlin delivery stops connected by driving directions."],
  "Pharmacy nearby": ["Pharmacy.jpg", "Pins for nearby pharmacies around the Paris hotel."],
  "Apartment shortlist": ["Apartments.jpg", "The shortlisted Amsterdam apartments and their location relative to Centraal."]
}
const sections = examples.map(({title,request,data,hint,source,destination}, index)=>{
  if (!request.trim() || !data.trim() || !hint.trim()) throw Error("Missing example instructions for "+title)
  if (!screenshots[title]) throw Error("Missing screenshot for "+title)
  const [file, alt] = screenshots[title]
  const image = '@Image(source: "'+file+'", alt: "'+alt+'")\n\n'
  const pdf = title === "Volunteer sign-up" ? "[Download the sign-up PDF](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf)\n\n" : ""
  const section = examples[index-1]?.destination === destination ? "" : "## "+destination+"\n\n"
  return section+"### "+title+"\n\n“"+request+"”\n\nWith it: "+data+"\n\n"+hint+"\n\n"+image+pdf+fence(source)
})
write("Examples", "# Explore the playground\n\nTry "+examples.length+" everyday requests and the native interfaces they produce.\n\n## Overview\n\nEach request comes with a saved OpenUI Lang response, and each shows something different: Swift Charts for a year of spending, a lease with its risky clauses highlighted, a sign-up sheet with a signature, an invoice that gets a PAID stamp, a printed trip pack with an Apple Maps image, and routes, drive times and nearby places from Apple Maps. Run `swift run Playground` in the repository, select an example and press Command-I to see the request, the program, the live state and the last host event. Press Command-R to replay the stream.\n\nIn PDFKit, edit shaded fields and choose Apply Changes to recalculate the document in place. Switch to AppKit for live controls and hand-drawn signatures. Select WidgetKit to choose metrics, ActivityKit to preview changing status, Charts to compare numeric columns or EventKit to check local times and save a calendar file. Quick Look opens a copy for review. Choose Edit in PDFKit to change the underlying answer. Each destination filters the sidebar to compatible examples. The PDFKit tab lists the documents meant to be sent, and the MapKit tab lists the places and routes. Use `swift run Playground --pdfkit` or `swift run Playground --mapkit` to start on a tab. Requests are local and no model key is needed. The map examples ask Apple Maps for places, directions and street views, so they need internet access.\n\nThe playground acts as the host app. CopyToClipboard writes to the clipboard. With a model configured, @ToAssistant opens an editable preview of the message and its explicit context. Choose Send to stream a new interface or Cancel to keep the current one. Without a model, inspect the event with Command-I. Links stay in the inspector.\n\nIn your app, give the model ``AppleDocument/prompt`` and the request on your server, then stream the returned program to ``AppleDocument/consume(_:)``. Give the model verified data for facts such as prices, availability and coordinates.\n\n"+sections.join("\n\n"))
const signatures = prompt.split("\n").filter(line=>line.includes(" — "))
const missing = signatures.map(line => line.split("(")[0]).filter(name =>
  !examples.some(example => new RegExp("\\b" + name + "\\(").test(example.source)))
if (missing.length) throw Error("Missing playground examples for " + missing.join(", "))
write("Components", "# Component reference\n\nUse these "+signatures.length+" signatures in your OpenUI Lang program. Arguments are positional.\n\n## Choosing a component library\n\nUse the Apple catalog when generating responses. The renderer uses the official OpenUI Lang parser. Component signatures belong to the selected library.\n\nStack supports children, row or column direction and gap. Buttons groups native buttons. TextContent renders selectable plain text in three sizes. Web layout options such as wrap and justify, Markdown styling and Tabs are outside this catalog. Form, Input, Select, Table and BarChart use the Apple signatures below.\n\nTry this program in the inspector. The first text appears before the final statement arrives.\n\n"+fence('$n = 1\nroot = Stack([body, Metric("Copies", $n), actions], "column", "s")\nbody = TextContent("Prints", "large")\nactions = Buttons([Button("Add", @Set($n, $n + 1))], "row")')+"\n\n"+signatures.map(line=>{
  const [signature, description] = line.split(" — ")
  return "## "+signature.split("(")[0]+"\n\n"+description+".\n\n"+fence(signature)
}).join("\n\n")+"\n\nUse the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.")
write("Streaming", [
  "# Streaming, bindings and recovery",
  "Deliver partial answers, validate input and recover from interrupted connections.",
  "## What happens during a stream",
  "Consider the volunteer sign-up. A volunteer picks a shift while the signature pad and the submit button are still arriving. The renderer needs both the partial program and the current selection. Keeping one document lets an edit made between chunks survive the next render.",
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
  "Use the same variable in multiple controls to synchronize them. A declaration fills a pristine value while explicit edits win over later defaults. A control without a binding keeps its own value under its statement name, so it survives later chunks and edits that leave the statement in place.",
  fence('$count = 0\nroot = Card([meter, add, clear])\nmeter = Progress($count)\nadd = Button("Add ten", @Set($count, $count < 100 ? $count + 10 : 100))\nclear = Button("Reset", @Reset($count))'),
  "## Apply an edit from the model",
  "A follow-up such as “add a cleaning fee” does not need a new answer. Ask the model for only the statements that change and pass them to ``AppleDocument/applyPatch(_:)``. A statement with a new value replaces the old one, a new name is added and `name = null` removes a statement. Values the person already entered stay in place, and so do the controls showing them.",
  fence('cleaning = Checkbox("Professional cleaning · $120", $cleaning)\n$cleaning = false\nrooms = Form([walls, carpet, keys, kitchen, cleaning])'),
  "Patches use the same merge as the reference implementation, so a backend that already produces OpenUI Lang edits works unchanged.",
  "## Respond to buttons",
  "Buttons run `@Set`, `@Reset` and `@Run` locally. Every other step becomes a ``HostAction`` delivered to the handler you pass to the document. Each event carries the step in ``HostAction/request`` and, as the OpenUI Lang specification requires, the name and values of the form the button belongs to. Give a `Form` a name to group its fields. ``HostAction/json`` holds the event in the shape the specification defines, ready to send back to your server.",
  "```swift\nlet copy = CustomAction(\"CopyToClipboard\", parameters: [\"text\"], description: \"Copies text to the clipboard\")\nlet model = try AppleDocument(components: [], tools: [], actions: [copy]) { event in\n    switch event.request {\n    case .custom(\"CopyToClipboard\", let params):\n        copyText(from: params)\n    case .continueConversation(let message, _):\n        send(message, form: event.formStateJSON)\n    case .openURL(let url):\n        review(url)\n    case .custom:\n        break\n    }\n}\n```",
  "Register a ``CustomAction`` for each step your app performs, such as copying text or adding a calendar event. The document describes the action to the model in ``AppleDocument/prompt`` and rejects steps nobody registered.",
  "## Diagnose incomplete answers",
  "Inspect ``AppleDocument/issues`` after the final chunk. Each ``Issue`` has the specification’s error code, such as `unknown-component` or `tool-not-found`, and the statement it belongs to. ``AppleDocument/errors`` gives the same list as readable lines. Check unresolved references, field types and table widths. The renderer limits each tree to 512 leaf controls and 1,024 total nodes. Register typed query and mutation handlers with \x60\x60AppleTool\x60\x60. Inspect pendingTools and toolFailures, and call retryQueries() to retry reads. Writes require a new press. By default only local @Set and @Reset plans run. Register a host handler to receive @OpenUrl and @ToAssistant events."
].join("\n\n"))

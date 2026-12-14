import OpenUILang

/// The component signatures used by the parser and by model prompts.
///
/// Send ``prompt`` to your existing model with a task description. Use the same
/// version of the package for both the prompt and the client.
public enum AppleCatalog {
    private struct Component {
        let name: String
        let parameters: [(String, String)]
        let description: String

        init(_ name: String, _ description: String, _ parameters: (String, String)...) {
            self.name = name
            self.parameters = parameters
            self.description = description
        }

        init(name: String, arguments: [String], description: String) {
            self.name = name
            self.parameters = arguments.map { ($0, "any") }
            self.description = description
        }

        var signature: String {
            let args = parameters.map { "\($0.0): \($0.1)" }.joined(separator: ", ")
            return "\(name)(\(args))"
        }

        var definition: PropValue {
            let properties = parameters.map { key, type -> (String, PropValue) in
                let kind = type.hasSuffix("[]") ? "array" : type
                if ["array", "string", "number", "object"].contains(kind) {
                    return (key, .record([("type", .string(kind))]))
                }
                return (key, .record([]))
            }
            // Like lang-core's library JSON, each definition carries its description, so OpenUI Cloud can describe it.
            return .record([("properties", .record(properties)), ("description", .string(description))])
        }
    }

    private static let components: [Component] = {
        let text = ("text","string"), label = ("label","string"), children = ("children","Component[]")
        let strings = ("options","string[]"), selection = ("value","$binding<string>")
        let toggle = ("value","$binding<boolean>"), amount = ("value","$binding<number>")
        let min = ("min","number"), max = ("max","number"), pins = ("pins","[string,number,number][]")
        return [
            Component("Diagram", "Vector drawing on a 600 by 240 canvas. Marks are [kind, color, coordinates...] with rect or ellipse x y w h, circle x y r, line x1 y1 x2 y2, polygon or polyline xy pairs, curve four xy pairs, text x y string. Colors ink, muted, paper, white, blue, teal, green, orange, indigo, pink, gray. Up to 128 marks.", label, ("marks","any[][]")),
            Component("Symbol", "Accessible status with a semantic SF Symbol. Use calendar, clock, delivery, check, warning, book, location, chart, budget or ticket.", ("name","string"), label),
            Component("Flashcard", "Study prompt with hint and optional Boolean binding for the revealed side.", ("front","string"), ("back","string"), ("hint","string"), toggle),
            Component("ImageGallery", "Choose a host image by ID. Each row is [id, caption]. Use only IDs supplied by the host, never URLs.", label, ("items","string[][]"), selection),
            Component("Comparison", "Choose one of two options. Rows are [attribute, first value, second value] strings. Bind the option name.", label, strings, ("rows","string[][]"), selection),
            Component("Timeline", "Ordered milestones [unique time, title, detail]. Bind the time.", label, ("items","string[][]"), selection),
            Component("Accordion", "Expandable [title, detail] sections. Bind one title or an empty string to collapse all.", label, ("items","string[][]"), selection),
            Component("Tabs", "Switch between [title, summary] panels. Bind the active title and reuse it in other controls.", label, ("items","string[][]"), selection),
            Component("Citation", "Expand an exact supplied quote. Pass the source name, page or section, quote and a Boolean binding.", ("source","string"), ("locator","string"), ("quote","string"), toggle),
            Component("SuggestionChips", "Choose a short next step. Bind one of the options. Confirm any external action with a separate button.", label, strings, selection),
            Component("RankedList", "Rank [name, numeric score, reason] rows highest first. Bind a name, not its position.", label, ("items","any[][]"), selection),
            Component("Calendar", "Pick a YYYY-MM-DD day. Supply [date, event] rows, including repeated dates or an empty list.", label, ("items","string[][]"), selection),
            Component("TreeView", "Browse [slash-separated path, detail] rows. Bind a complete path. Use unique leaf paths.", label, ("items","string[][]"), selection),
            Component("Stack", "Native row or column with optional gap from none through 2xl", children, ("direction","string"), ("gap","string")),
            Component("Buttons", "Button group, row by default", ("buttons","Button[]"), ("direction","string")),
            Component("TextContent", "Selectable plain text with small, default or large sizing", text, ("size","string")),
            Component("Card", "Vertical card", children),
            Component("Form", "Stack of editable controls. A name groups their values in host events", children, ("name","string")),
            Component("Row", "Equal-width horizontal group", children),
            Component("Column", "Vertical group", children),
            Component("SoundHeader", "Audio title and subtitle", text, label),
            Component("Heading", "Title and PDF bookmark", text),
            Component("Text", "Selectable paragraph", text),
            Component("Divider", "Section separator"),
            Component("Badge", "Short status label", text),
            Component("Metric", "A labelled value", label, ("value","any")),
            Component("List", "Bulleted items", ("items","string[]")),
            Component("Table", "Searchable sortable rows matching header width", ("headers","string[]"), ("rows","any[][]")),
            Component("Checkbox", "Checkbox", label, toggle),
            Component("Toggle", "Switch", label, toggle),
            Component("Input", "Text entry with optional validation object", label, selection, ("rules","object")),
            Component("Select", "One of the options", label, strings, selection),
            Component("Segmented", "Short exclusive choices", label, strings, selection),
            Component("DatePicker", "Calendar day as YYYY-MM-DD", label, selection),
            Component("Radio", "One of a few options, all visible", label, strings, selection),
            Component("TextArea", "Multi-line text entry", label, selection),
            Component("Signature", "Signature pad. Value is the drawn strokes, [] until signed", label, ("value","$binding<array>")),
            Component("Slider", "Continuous numeric range", label, min, max, amount),
            Component("Stepper", "Increment a number by one", label, min, max, amount),
            Component("Button", "Action permitted by the host", label, ("action","ActionExpression")),
            Component("Progress", "Percentage from 0 to 100", ("value","number")),
            Component("BarChart", "Bars per label. Values are numbers, or {series: numbers} for grouped bars", ("labels","string[]"), ("values","number[]|object")),
            Component("LineChart", "Trend across ordered labels. Values are numbers, or {series: numbers} for several lines", ("labels","string[]"), ("values","number[]|object")),
            Component("AreaChart", "Stacked areas across ordered labels. Values are numbers or {series: numbers}", ("labels","string[]"), ("values","number[]|object")),
            Component("PieChart", "Share of a whole as a donut", ("labels","string[]"), ("values","number[]")),
            Component("Gauge", "Circular percentage from 0 to 100", label, ("value","number")),
            Component("Sparkline", "Ordered numeric series", label, ("values","number[]")),
            Component("Highlight", "Exact quote from the attached PDF to highlight, with a note. tone: info or warning", ("quote","string"), ("note","string"), ("tone","string")),
            Component("Stamp", "Rubber stamp such as PAID or APPROVED. Empty text hides it. tone: positive, negative or neutral", text, ("tone","string")),
            Component("Watermark", "Diagonal text on every printed page, such as DRAFT. Empty text hides it", text),
            Component("PageBreak", "Start a new printed page"),
            Component("Map", "Points as [title, latitude, longitude]", pins),
            Component("Route", "Ordered stops. With a path of [latitude, longitude] points, draws that path; otherwise straight lines", pins, ("path","[number,number][]")),
            Component("Area", "Circle of a radius in meters around a point", label, ("latitude","number"), ("longitude","number"), ("meters","number")),
            Component("LookAround", "Street-level imagery of a place", label, ("latitude","number"), ("longitude","number"))
        ]
    }()

    /// Ordered positional signatures with short descriptions, suitable for a component browser.
    ///
    /// Use these strings to populate a component browser or inspect the exact positional order expected by the Apple library. The first entry begins with the component name and its arguments.
    ///
    /// ```swift
    /// for signature in AppleCatalog.signatures { print(signature) }
    /// ```
    ///
    /// This list contains the built-in components. For custom registrations, use the configured document’s ``AppleDocument/specJSON``. See <doc:Components> for examples.
    public static let signatures = components.map { $0.signature + " — " + $0.description }

    /// Instructions and the complete catalog for a text-generating model.
    ///
    /// Give these instructions to the model alongside your app’s trusted data and a separate user request. For a trip estimate, supply the rates and ask for a control to change the number of nights.
    ///
    /// The model returns OpenUI Lang text. Send each new piece to ``AppleDocument/push(_:)`` and finish once. Use ``AppleDocument/prompt`` instead when your app registers extra controls, tools or external actions.
    public static let prompt = instructions(actions: "Only @Set and @Reset are allowed.") + "\n" + FunctionRegistry([], environment: .init()).prompt

    /// The base instructions with one line describing which actions the program may use.
    static func instructions(actions: String) -> String {
        """
        Return only OpenUI Lang. Declare $variables before use. Put root = Card([title, body])
        before named child statements so controls appear progressively. Use one assignment per line.
        Binding arguments accept a literal or a declared $variable. \(actions)
        Build the smallest interface that answers the question. For a decision, show the outcome,
        expose uncertain inputs as bound controls, and derive totals, charts and actions from the same values.
        Keep known facts fixed. Ask for missing inputs instead of inventing prices, places or evidence.
        Use Table for exact comparisons and numeric cells for charting. Match labels and series lengths.
        For a widget use distinct, stable Metric labels. For editable PDFs use bound fields.
        A map needs verified coordinates or a registered lookup. Never invent a query or action.
        When @ToAssistant is allowed, use it for a new question that needs reasoning. Include only
        relevant choices in the context object. Use local expressions for recalculation.
        Example:
        $guests = 8
        root = Card([title, guests, cost, verdict, reset])
        title = Heading("Dinner for friends")
        guests = Stepper("Guests", 1, 20, $guests)
        total = $guests * 15
        cost = Metric("Total (USD)", total)
        verdict = Text(total <= 150 ? "$" + (150 - total) + " left" : "$" + (total - 150) + " over budget")
        reset = Button("Start over", @Reset($guests))

        """ + signatures.joined(separator: "\n")
    }

    // JSONEncoder does not preserve positional property order. OpenUILang records do.
    static var names: Set<String> { Set(components.map(\.name)) }

    @MainActor static func spec(_ additions: [NativeComponent], actions: [CustomAction], functions: FunctionRegistry) -> LangText {
        let all = components + additions.map { Component(name: $0.name, arguments: $0.arguments, description: $0.description) }
        var schema: [(String, PropValue)] = [("$defs", .record(all.map { ($0.name, $0.definition) }))]
        schema.append(("functions", functions.definitions))
        if !actions.isEmpty {
            schema.append(("actions", .record(actions.map { action in
                (action.name, .record([
                    ("description", .string(action.description)),
                    ("params", .record([
                        ("type", .string("object")),
                        ("properties", .record(action.parameters.map { ($0, .record([])) })),
                        ("required", .list(action.parameters.map { .string($0) }))
                    ]))
                ]))
            })))
        }
        return PropValue.record([
            ("root", .string("Card")),
            ("functions", functions.metadata),
            ("components", .record(all.map { ($0.name, .record([
                ("signature", .string($0.signature)), ("description", .string($0.description))
            ])) })),
            ("schema", .record(schema))
        ]).json()
    }
}

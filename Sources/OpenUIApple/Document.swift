import CoreGraphics
import Foundation
import OpenUILang
import OpenUIAppleWidgets

enum Layout {
    case leaf(Block)
    case group(String, String, [Layout], spacing: CGFloat)

    var key: String {
        switch self {
        case .leaf(let block): return block.id + "/" + block.type
        case .group(let path, let type, _, _): return path + "/" + type
        }
    }
}

extension PropValue {
    var text: String {
        if case .string(let s) = kind { return s.string }
        if case .null = kind { return "" }
        return description
    }
    var isString: Bool {
        if case .string = kind { return true }
        return false
    }
    var number: Double? {
        if case .number(let n) = kind, n.isFinite { return n }
        return nil
    }
    var array: [PropValue] {
        if case .array(let a) = kind { return a.items }
        return []
    }
}

struct Pin: Equatable {
    let name: String
    let latitude, longitude: Double

    init?(name: String, latitude: Double?, longitude: Double?) {
        guard !name.isEmpty, let latitude, let longitude,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    init?(_ value: PropValue) {
        let row = value.array
        guard row.count == 3, row[0].isString, !row[0].text.isEmpty,
              let lat = row[1].number, let lon = row[2].number,
              (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
        name = row[0].text
        latitude = lat
        longitude = lon
    }
}

struct Block {
    let id: String
    let type: String
    let props: PropObject
    let field: String
    let value: PropValue
    let partial: Bool
    let custom: ConfiguredView?
    let hostEnabled: Bool
    /// The nearest enclosing named `Form`, or `nil` at page level.
    let form: String?
    /// The field's name in host events: its `name` prop, its statement name or its path.
    let fieldName: String
    /// Whether the value is bound to a `$variable` instead of local field state.
    let bound: Bool
    subscript(_ key: String) -> PropValue { props[key] ?? .null }
    var label: String { self["label"].text }
    var options: [String] { self["options"].array.map(\.text) }
    var pins: [Pin] {
        if type == "Area" || type == "LookAround" {
            return Pin(name: label, latitude: self["latitude"].number, longitude: self["longitude"].number).map { [$0] } ?? []
        }
        return self["pins"].array.compactMap(Pin.init)
    }
    /// A Route's drawn path as latitude, longitude pairs, such as the geometry from the directions tool.
    var path: [Pin] {
        self["path"].array.compactMap { point in
            let pair = point.array
            return pair.count == 2 ? Pin(name: "·", latitude: pair[0].number, longitude: pair[1].number) : nil
        }
    }
    /// The statement that produced this block, as diagnostics name it.
    var statement: String { String(id.split(separator: ":").last ?? "") }
    var validation: String? {
        guard type == "Input", !partial else { return nil }
        return validate(value, parseStructuredRules(self["rules"]))
    }
    var bounds: ClosedRange<Double>? {
        guard let low = self["min"].number, let high = self["max"].number, low < high,
              (high - low).isFinite else { return nil }
        return low...high
    }
    var action: ActionPlan? {
        guard !partial, case .action(let plan) = self["action"].kind,
              !plan.steps.isEmpty, plan.steps.allSatisfy({
                  switch $0 {
                  case .set, .reset, .run: return true
                  case .continueConversation, .custom: return hostEnabled
                  case .openURL(let target): return hostEnabled && Self.https(target.string) != nil
                  default: return false
                  }
              }) else { return nil }
        return plan
    }
    static func https(_ target: String) -> URL? {
        guard let url = URL(string: target), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }
    var lines: [String] {
        if let custom { return [custom.text] }
        if let panel = AnswerPanel(self) { return panel.lines }
        switch type {
        case "Diagram": return [label]
        case "List": return self["items"].array.map { "•  " + $0.text }
        case "Map", "Route": return pins.map { "\($0.name)   \($0.latitude), \($0.longitude)" }
        case "Area": return [label + "   within \(self["meters"].text) m of \(self["latitude"].text), \(self["longitude"].text)"]
        case "LookAround": return [label + "   street view at \(self["latitude"].text), \(self["longitude"].text)"]
        case "Highlight": return ["“" + self["quote"].text + "”", self["note"].text].filter { $0 != "“”" && !$0.isEmpty }
        case "Signature": return [label + (Strokes.read(value).isEmpty ? "   not signed" : "   signed")]
        case "Stamp", "Watermark": return self["text"].text.isEmpty ? [] : [self["text"].text.uppercased()]
        case "PageBreak": return []
        case "Radio", "TextArea": return [label + "   " + value.text]
        case "Gauge": return [label + "   " + value.text + "%"]
        case "Sparkline": return [label + "   " + self["values"].array.map(\.text).joined(separator: " → ")]
        case "Progress": return [value.text + "%"]
        case _ where ChartData.types.contains(type): return ChartData(self).lines
        case "Table": return ([self["headers"]] + self["rows"].array).map { $0.array.map(\.text).joined(separator: "   |   ") }
        case "SoundHeader": return [self["text"].text, label]
        case "Divider": return ["────────────────────────"]
        case "Select", "Segmented", "Slider", "Stepper", "Metric", "DatePicker": return [label + "   " + value.text]
        default: return [self["text"].text]
        }
    }
}

final class Diagnostics: @unchecked Sendable {
    private let lock = NSLock()
    private var logged: [OpenUIError] = []
    func log(_ error: OpenUIError) { lock.withLock { logged.append(error) } }
    var errors: [OpenUIError] { lock.withLock { logged } }
    var issues: [Issue] { errors.map(Issue.init) }
}

/// One problem found while parsing, evaluating or rendering an answer.
///
/// Spec errors keep their OpenUI Lang code, such as `unknown-component` or `tool-not-found`, and the
/// statement they came from. Use the statement to show a diagnostic where a component would have
/// appeared. Checks this renderer adds on top of the spec, such as a Gauge outside 0 to 100, use the
/// code `renderer`.
///
/// ```swift
/// for issue in document.issues where issue.code == "unknown-component" {
///     print("Could not draw", issue.statementId ?? "a component")
/// }
/// ```
public struct Issue: Equatable, Sendable, CustomStringConvertible {
    /// An OpenUI Lang error code, or `renderer` for this package's own checks.
    /// Warnings describe recoverable fallback rendering. Only errors block actions.
    public enum Severity: String, Sendable {
        /// The renderer can display a fallback and continue accepting actions.
        case warning
        /// The program needs a correction before the host can act on it.
        case error
    }
    /// How the host should treat this diagnostic.
    public let severity: Severity
    /// Stable diagnostic code.
    public let code: String
    /// The statement the problem belongs to, when known.
    public let statementId: String?
    /// Text for a developer or a model. Review it before showing it to a customer.
    public let message: String
    /// The message, prefixed by its spec code when it has one.
    public var description: String { code == Issue.renderer ? message : code + ": " + message }

    static let renderer = "renderer"

    init(code: String = Issue.renderer, severity: Severity = .error, statementId: String? = nil, _ message: String) {
        self.severity = severity
        self.code = code
        self.statementId = statementId
        self.message = message
    }

    init(_ error: OpenUIError) {
        self.init(code: error.code.rawValue, severity: error.severity == .warning ? .warning : .error, statementId: error.statementId, error.message)
    }
}

/// A session that parses OpenUI Lang and owns one answer’s interactive state.
///
/// Keep this object alive while the answer is visible. Connect ``onChange`` before calling ``push(_:)``. After ``finish()``, controls can still update bound variables.
///
/// ## Topics
///
/// ### Receiving text
/// - ``init()``
/// - ``push(_:)``
/// - ``consume(_:)``
/// - ``applyPatch(_:)``
/// - ``prompt``
/// - ``finish()``
/// - ``reset()``
///
/// ### Inspecting a render
/// - ``onChange``
/// - ``state``
/// - ``value(_:as:)``
/// - ``nodes``
/// - ``issues``
/// - ``errors``
/// - ``hasMap``
///
/// ### Creating a document
/// - ``pdf()``
/// - ``makeForm()``
/// - ``snapshotMaps()``
/// - ``annotate(_:)``
@MainActor
public final class AppleDocument {
    private let tools: ToolSession
    /// Map images from ``snapshotMaps()``, keyed by the map's contents, for printing.
    var mapImages: [String: CGImage] = [:]
    /// Statement identifiers currently waiting for a query or mutation.
    ///
    /// Use these identifiers to show progress next to the affected controls. In Print quote, the price appears under the statement `quote`. The handler is named `price`. Compare against the statement name.
    ///
    /// ```swift
    /// let estimating = document.pendingTools.contains("quote")
    /// ```
    ///
    /// While a query refreshes, controls keep showing its last result. When the operation leaves this set, check ``toolFailures`` before treating it as successful.
    public var pendingTools: Set<String> { tools.pending }
    /// Failures by statement identifier. A failed query stays failed until explicitly retried or its input changes.
    ///
    /// A price service can fail even when the entire program is valid. Look up the affected statement to show an error beside the estimate. Check ``errors`` separately for malformed controls.
    ///
    /// ```swift
    /// if let reason = document.toolFailures["quote"] {
    ///     print("Could not refresh the estimate", reason)
    /// }
    /// ```
    ///
    /// Review handler error text before displaying it to a customer. Use ``retryQueries()`` for failed reads.
    public var toolFailures: [String: String] { tools.failures }

    /// Retries failed reads only. A failed write always needs another button press.
    ///
    /// Offer a retry when the connection returns. For example, a failed price lookup can run again without repeating a successful Save quote action. The document keeps successful queries cached when their inputs stay the same.
    ///
    /// This method returns immediately during streaming. After you call it, observe ``pendingTools`` and ``toolFailures`` from ``onChange``.
    public func retryQueries() {
        guard !streaming else { return }
        for q in result.queryStatements where tools.failures[q.statementId] != nil { tools.invalidate(q.statementId) }
        render(streaming: false)
    }

    private let library: Library
    private let custom: [String: NativeComponent]
    private let onAction: ((HostAction) -> Void)?
    /// An ordered library specification to share with your backend. Preserves positional argument order.
    ///
    /// Send this JSON to the prompt generator that serves this particular app. If you register a custom Score control, a server using only the built-in catalog cannot describe that control to the model.
    ///
    /// ```swift
    /// let schema = Data(document.specJSON.utf8)
    /// try schema.write(to: destination, options: .atomic)
    /// ```
    ///
    /// Preserve key order when transporting the schema. OpenUI Lang maps arguments to properties by position. Use ``prompt`` if your backend accepts plain text instructions.
    public let specJSON: String
    /// The built-in prompt extended with registered component names, tools and host action permissions.
    ///
    /// Use these instructions when the document registers a custom component, a tool or a custom action. For example, a model generating the Print quote program needs to know which handler calculates the price and which handler saves it.
    ///
    /// Send the instructions as trusted configuration and keep the user request separate. The host must still validate tool arguments and permissions. See ``AppleCatalog/prompt`` for the built-in catalog.
    public let prompt: String
    /// The system prompt for OpenUI Cloud: a configuration block carrying this document's library, followed by ``prompt``.
    ///
    /// OpenUI Cloud reads the block, checks the model's answer against the library and corrects errors as it streams. Send it with ``ChatCompletions/openUICloud(apiKey:model:session:)``. For any other provider, send ``prompt``.
    ///
    /// ```swift
    /// let model = ChatCompletions.openUICloud(apiKey: key)
    /// try await document.consume(model.stream(system: document.cloudPrompt, user: request))
    /// ```
    public let cloudPrompt: String
    private var parser: StreamParser
    private(set) var result: ParseResult
    /// The program text: every chunk since the last reset, with patches merged in.
    private(set) var source = ""
    /// Changes whenever the program or the state store changes. A query result alone leaves it unchanged.
    private(set) var revision = 0

    private(set) var applyingForm = false

    func commitForm(_ values: [String: PropValue], revision: Int) throws {
        guard self.revision == revision, !streaming, pendingTools.isEmpty else {
            throw FormIssue("The answer changed. Open a fresh preview before applying edits.")
        }
        var next = store
        for (key, value) in values { next.set(key, value) }
        store = next
        if !values.isEmpty {
            applyingForm = true
            defer { applyingForm = false }
            self.revision += 1
            render(streaming: false)
        }
    }

    private var store = Store()
    private(set) var layout: [Layout] = []
    private var visited = 0
    private(set) var blocks: [Block] = []
    /// Parser, runtime, tool and component problems for the latest render, with codes and statements.
    ///
    /// Check again after ``finish()`` for unresolved references and incomplete input. Each issue names
    /// the statement it came from when one is known, so a host can show a diagnostic in place of a
    /// component it could not draw. ``errors`` lists the same problems as text.
    public private(set) var issues: [Issue] = []
    /// Parser, runtime and component diagnostics for the latest render.
    ///
    /// Check again after ``finish()`` for unresolved references and incomplete input.
    ///
    /// A forward reference can be unresolved for most of the stream. Keep rendering the available controls while text arrives, then show any remaining problems next to the answer.
    ///
    /// ```swift
    /// document.finish()
    /// for issue in document.errors { print(issue) }
    /// ```
    ///
    /// A valid answer can still encounter a network error. Inspect ``toolFailures`` for registered operations and catch transport errors from ``consume(_:)``. Use ``issues`` for codes and statements.
    public var errors: [String] { issues.filter { $0.severity == .error }.map(\.description) }
    /// Called after a stream update, reset or local edit.
    ///
    /// Capture the document weakly to avoid a retain cycle.
    ///
    /// ```swift
    /// document.onChange = { [weak document, weak view] in
    ///     if let document { view?.display(document) }
    /// }
    /// ```
    public var onChange: (() -> Void)?
    /// Visible leaf identifiers and component names in display order.
    ///
    /// Use this list in an inspector to check which controls have appeared so far. A card containing a heading and checkbox contributes two leaves. Removing the checkbox changes the list on the next render.
    ///
    /// ```swift
    /// let outline = document.nodes.joined(separator: "\n")
    /// ```
    ///
    /// Treat these strings as diagnostics. Use named bindings in ``state`` when another part of the app needs a value.
    public var nodes: [String] { blocks.map { "\($0.id)  \($0.type)" } }
    /// Current bindings and local fields as JSON-formatted strings keyed by variable name or field.
    ///
    /// For a checked control bound to `$packed`, `state["$packed"] == "true"`. A field without a binding
    /// is keyed by its name, prefixed with its form's name inside a named `Form`: `contact/email`.
    ///
    /// Use ``value(_:as:)`` to read a decoded value. A snapshot may include private form data. Send only the fields needed by the receiving service.
    public var state: [String: String] {
        Dictionary(uniqueKeysWithValues: store.snapshot.entries.map { ($0.key, $0.value.description) })
    }

    /// Decodes the current value of a `$variable` or field, or returns `nil` when it has no value.
    ///
    /// ```swift
    /// let nights = try document.value("$nights", as: Int.self)
    /// let day = try document.value("$day", as: String.self)
    /// ```
    ///
    /// - Throws: A `DecodingError` when the value has a different shape.
    public func value<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T? {
        guard let value = store.get(name), value != .null else { return nil }
        return try JSONDecoder().decode(T.self, from: Data(value.json().string.utf8))
    }

    /// Whether at least one valid geographic pin is available for ``AnswerMap``.
    ///
    /// A location can arrive after the rest of the response. Recheck this property from ``onChange`` to enable a map destination when the first valid point appears.
    ///
    /// ```swift
    /// map.isHidden = !document.hasMap
    /// if document.hasMap { map.display(document) }
    /// ```
    ///
    /// A single pin is sufficient. A Route requires at least two stops. Review ``errors`` before presenting a route as complete.
    public var hasMap: Bool { blocks.contains { !$0.pins.isEmpty } }

    /// Compiles the component library and prepares an empty stream. Throws if the schema is invalid.
    ///
    /// Create one document per answer and retain it alongside an ``AnswerView``. The default configuration supports local bindings and reset actions. It has no external handlers.
    ///
    /// ```swift
    /// let document = try AppleDocument()
    /// document.push("root = Text(\"Hello from AppKit\")")
    /// document.finish()
    /// ```
    ///
    /// Use ``init(components:tools:actions:onAction:)`` to supply host operations. See <doc:GettingStarted> to connect a controller.
    public convenience init() throws { try self.init(components: [], tools: [], actions: []) }

    /// Registers typed native components and opts into host events.
    ///
    /// Invalid or duplicate registrations throw before any program is evaluated.
    /// Host events are disabled until the stream finishes and all fields validate.
    ///
    /// For a complete view registration, see ``NativeComponent``.
    public convenience init(components: [NativeComponent], onAction: ((HostAction) -> Void)? = nil) throws {
        try self.init(components: components, tools: [], actions: [], onAction: onAction)
    }

    /// Creates a document with allowlisted query and mutation handlers.
    ///
    /// Use this initializer for answers that need a data source. Register the smallest set of operations the current user can access. Two registrations cannot share a tool name.
    ///
    /// The Print quote example registers a query to calculate a total and a mutation to save it. Changing the quantity reruns the query. Only a button press requests a save. See ``AppleTool`` for a typed handler and <doc:Examples> for the program.
    public convenience init(components: [NativeComponent], tools registrations: [AppleTool], onAction: ((HostAction) -> Void)? = nil) throws {
        try self.init(components: components, tools: registrations, actions: [], onAction: onAction)
    }

    /// Creates a document with native components, data tools and custom host actions.
    ///
    /// Pass empty arrays for anything you do not need. Inspect each request before opening a destination, forwarding context or running a custom action.
    ///
    /// ```swift
    /// let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text")
    /// let document = try AppleDocument(components: [], tools: [], actions: [copy]) { event in
    ///     print(event.json)
    /// }
    /// ```
    ///
    /// - Throws: ``RegistrationError`` for an invalid or duplicate name, or for custom actions without a handler.
    public convenience init(components: [NativeComponent], tools registrations: [AppleTool], actions: [CustomAction],
                            onAction: ((HostAction) -> Void)? = nil) throws {
        try self.init(functions: [], components: components, tools: registrations, actions: actions, onAction: onAction)
    }

    /// Add pure calculations and optionally provide a document-local clock, time zone and random source.
    public convenience init(functions: [AppleFunction], environment: FunctionEnvironment = .init(),
                            components: [NativeComponent] = [], tools registrations: [AppleTool] = [],
                            actions: [CustomAction] = [], onAction: ((HostAction) -> Void)? = nil) throws {
        let identifier = #/[A-Z][A-Za-z0-9_]*/#, parameter = #/[A-Za-z][A-Za-z0-9_]*/#
        var reserved: Set<String> = ["Count", "First", "Last", "Sum", "Avg", "Min", "Max", "Sort", "Filter", "Round", "Abs", "Floor", "Ceil", "Action", "Query", "Mutation", "Set", "Reset", "Run", "ToAssistant", "OpenUrl", "Each"]
        reserved.formUnion(IntelligentFunctions.calls.keys)
        for function in functions {
            guard function.name.wholeMatch(of: identifier) != nil, reserved.insert(function.name).inserted,
                  !AppleCatalog.names.contains(function.name),
                  Set(function.parameters.map(\.name)).count == function.parameters.count,
                  function.parameters.allSatisfy({ $0.name.wholeMatch(of: parameter) != nil }) else {
                throw RegistrationError(name: function.name, reason: "Invalid or duplicate function")
            }
        }
        let calculations = FunctionRegistry(functions, environment: environment)
        var registry: [String: NativeComponent] = [:]
        for item in components {
            guard item.name.wholeMatch(of: identifier) != nil, !AppleCatalog.names.contains(item.name),
                  registry[item.name] == nil, !reserved.contains(item.name),
                  Set(item.arguments).count == item.arguments.count,
                  item.arguments.allSatisfy({ $0.wholeMatch(of: parameter) != nil }) else {
                throw RegistrationError(name: item.name, reason: "Invalid or duplicate component")
            }
            registry[item.name] = item
        }
        var actionNames: Set<String> = []
        for action in actions {
            guard action.name.wholeMatch(of: identifier) != nil, !reserved.contains(action.name),
                  !AppleCatalog.names.contains(action.name), registry[action.name] == nil,
                  actionNames.insert(action.name).inserted,
                  Set(action.parameters).count == action.parameters.count,
                  action.parameters.allSatisfy({ $0.wholeMatch(of: parameter) != nil }) else {
                throw RegistrationError(name: action.name, reason: "Invalid or duplicate action")
            }
        }
        if !actions.isEmpty && onAction == nil {
            throw RegistrationError(name: actions[0].name, reason: "Custom actions need an onAction handler")
        }
        var rule = onAction == nil ? "Only @Set and @Reset are allowed." : "Use @Set, @Reset, @OpenUrl with HTTPS or @ToAssistant."
        if onAction == nil && !registrations.isEmpty { rule = "Use @Set and @Reset for local changes." }
        if !actions.isEmpty { rule += " Custom actions: " + actions.map { "@" + $0.name }.joined(separator: ", ") + "." }
        var lines = [AppleCatalog.instructions(actions: rule)]
        if !registrations.isEmpty {
            lines.append("Use Query(name, args, defaults) for reads. Run writes only by @Run on a named Mutation(name, args).")
            for tool in registrations { lines.append(tool.kind.rawValue + " " + tool.name + " — " + tool.description) }
        }
        lines += components.map { $0.name + "(" + $0.arguments.joined(separator: ", ") + ") — " + $0.description }
        lines += actions.map { "@" + $0.name + "(" + $0.parameters.joined(separator: ", ") + ") — " + $0.description }
        lines.append(calculations.prompt)
        try self.init(schema: AppleCatalog.spec(components, actions: actions, functions: calculations), prompt: lines.joined(separator: "\n"),
                      components: registry, tools: registrations, functions: calculations.implementations, onAction: onAction)
    }

    // OpenUILang 1.3 validates unions more strictly than Lang 1.0 §6.3. Preserve
    // plain lists as data in action slots. Only a real ActionPlan can run.
    // Keep the published schema and positional property order intact.
    private static func parserSchema(_ schema: LangText) throws -> LangText {
        guard schema.string.contains("ActionExpression") else { return schema }
        let root = try PropValue(json: schema)
        guard case .object(let library) = root.kind,
              case .object(let body)? = library["schema"]?.kind,
              case .object(let defs)? = body["$defs"]?.kind,
              case .object(let expression)? = defs["ActionExpression"]?.kind,
              case .array(let options)? = expression["anyOf"]?.kind else { return schema }
        func replacing(_ object: PropObject, _ key: String, _ value: PropValue) -> PropValue {
            .record(object.entries.map { ($0.key, $0.key == key ? value : $0.value) })
        }
        let list = PropValue.record([("type", .string("array"))])
        let action = replacing(expression, "anyOf", .list(options.items + [list]))
        let definitions = replacing(defs, "ActionExpression", action)
        return replacing(library, "schema", replacing(body, "$defs", definitions)).json()
    }

    /// Builds a document from any library JSON. The conformance tests use the spec's test library.
    init(schema: LangText, prompt: String, components: [String: NativeComponent], tools registrations: [AppleTool],
         functions: [String: LibraryFunction] = [:], onAction: ((HostAction) -> Void)?) throws {
        tools = try ToolSession(registrations)
        custom = components
        self.onAction = onAction
        specJSON = schema.string
        self.prompt = prompt
        cloudPrompt = try Self.cloudPrompt(spec: specJSON, prompt: prompt)
        library = try Library(json: Self.parserSchema(schema), functions: functions)
        parser = library.stream()
        result = parser.finish()
        tools.changed = { [weak self] in self?.render(streaming: false) }
    }

    /// Encode this program with only the fields the host explicitly approves for persistence.
    public func storedMessage(fields: Set<String>, library: String? = nil) throws -> StoredAnswer {
        let values = store.snapshot.entries.filter { fields.contains($0.key) }.map { ($0.key, $0.value) }
        guard fields.count == values.count else { throw StoredAnswer.Failure.missingField }
        let context = PropValue.record([("formState", .record(values))]).json().string
        return try StoredAnswer(content: source, library: library, context: context, finished: !streaming)
    }

    /// Restore a trusted saved answer. Incomplete messages keep tools paused until finish().
    public func restore(_ message: StoredAnswer) throws {
        let state = try message.formState()
        reset()
        store.initialize(defaults: .empty, persisted: state)
        push(message.content)
        if message.finished { finish() }
    }

    /// Discards the program, all edits and diagnostics, then notifies the view.
    ///
    /// Call this before feeding an unrelated answer into an existing window. Cancel the old producer first, otherwise it can keep delivering text to the new answer.
    ///
    /// ```swift
    /// document.reset()
    /// document.push("root = Heading(\"Next trip\")")
    /// document.finish()
    /// ```
    ///
    /// Reset cancels pending operations. It cannot undo work a service has already completed. To restore just one field, use `@Reset($day)` in the program.
    public func reset() {
        revision += 1
        tools.reset()
        parser = library.stream()
        store = Store()
        source = ""
        mapImages = [:]
        result = parser.finish()
        blocks = []
        layout = []
        streaming = false
        issues = []
        onChange?()
    }

    /// Appends decoded text and evaluates available components.
    ///
    /// - Parameter chunk: Only the new text since the previous call, without transport framing.
    ///
    /// Keep line breaks between statements. A chunk can end in the middle of a string.
    ///
    /// A program can name a control before defining it. The title below can appear before the second field arrives. Keep the same document for all three pieces.
    ///
    /// ```swift
    /// document.push("root = Card([title, day])\n")
    /// document.push("title = Heading(\"Visit\")\n")
    /// document.push("day = Text(\"Friday\")")
    /// document.finish()
    /// ```
    ///
    /// If your server sends cumulative snapshots, extract each new suffix first. Passing the entire answer again duplicates the program. See <doc:Streaming>.
    public func push(_ chunk: String) {
        if !streaming { tools.reset() }
        revision += 1
        source += chunk
        result = parser.push(LangText(chunk))
        render(streaming: true)
    }

    /// Merges an edit from the model into the current program and keeps every edit the person made.
    ///
    /// In edit mode the model receives the current program and answers with only the statements it
    /// changed. A statement with an existing name replaces it, a new name is added and `name = null`
    /// deletes one. Statements `root` can no longer reach are removed. State declarations and their
    /// values stay. Prose around a fenced patch is ignored.
    ///
    /// Collect the whole patch before calling this method. Merging a half-written patch could remove
    /// statements that its unfinished `root` cannot reach yet.
    ///
    /// ```swift
    /// document.applyPatch(#"total = Metric("Total", $nights * 140)"#)
    /// ```
    ///
    /// Queries whose arguments are unchanged keep their results. Read ``issues`` afterwards for problems in the merged program.
    public func applyPatch(_ patch: String) {
        source = mergeStatements(LangText(source), LangText(patch)).string
        revision += 1
        parser = library.stream()
        _ = parser.push(LangText(source))
        result = parser.finish()
        render(streaming: false)
    }

    func canRun(_ id: String) -> Bool {
        !streaming && !hasErrors && !tools.pending.contains(id)
    }

    private var hasErrors: Bool { issues.contains { $0.severity == .error } }

    var hostReady: Bool { !streaming && !hasErrors && onAction != nil }
    private(set) var streaming = false
    /// Completes parsing and publishes final diagnostics without discarding local edits.
    ///
    /// Call once after the last text chunk. This resolves the remaining references, reports incomplete input and lets eligible queries start. A completed parse can still have pending operations.
    ///
    /// ```swift
    /// document.finish()
    /// let ready = document.errors.isEmpty && document.pendingTools.isEmpty
    ///     && document.toolFailures.isEmpty
    /// ```
    ///
    /// ``consume(_:)`` calls this for you on normal completion. Use ``reset()`` before starting another answer.
    public func finish() {
        revision += 1
        result = parser.finish()
        render(streaming: false)
    }

    /// Consumes an asynchronous sequence of decoded text chunks with cooperative cancellation.
    ///
    /// Use a fresh document for a new answer. A transport failure propagates to the caller
    /// and leaves the last partial render visible. Call ``reset()`` to discard it.
    ///
    /// Strip transport framing such as SSE event names and decode UTF-8 before yielding text. The document reports each change through ``onChange``. A clean end calls ``finish()`` automatically.
    ///
    /// ```swift
    /// try await document.consume(chunks)
    /// for issue in document.errors { print(issue) }
    /// ```
    ///
    /// See <doc:Streaming> for cancellation and recovery.
    public func consume(_ chunks: AsyncThrowingStream<String, Error>) async throws {
        for try await chunk in chunks {
            try Task.checkCancellation()
            push(chunk)
            await Task.yield()
        }
        try Task.checkCancellation()
        finish()
    }

    func edit(_ key: String, _ value: PropValue) {
        if store.set(key, value) {
            revision += 1
            render(streaming: streaming)
        }
    }

    /// The form state a host event carries, as of `state` (section 6.3 of the spec).
    private func formState(_ form: String?, _ state: Store) -> PropValue {
        var seen: Set<String> = []
        let fields: [(String, PropValue)] = blocks.compactMap { block in
            guard !block.bound, block.form == form, seen.insert(block.field).inserted,
                  let value = state.get(block.field) else { return nil }
            return (block.fieldName, .record([("value", value), ("componentType", .string(block.type.lowercased()))]))
        }
        if let form { return .record([(form, .record(fields))]) }
        let variables = state.snapshot.entries.filter { $0.key.hasPrefix("$") }.map { ($0.key, $0.value) }
        return .record(variables + fields)
    }

    func perform(_ plan: ActionPlan, form: String? = nil) {
        let diagnostics = Diagnostics()
        var next = store
        var events: [HostAction] = []
        for (index, step) in plan.steps.enumerated() {
            switch step {
            case .set(let key, let expression):
                let ctx = tools.context(next.snapshot, report: { diagnostics.log($0) })
                next.set(key, result.evaluate(expression, ctx))
            case .reset(let keys):
                for key in keys { next.set(key, result.stateDeclarations[key] ?? .null, pristine: true) }
            case .run(let id, let kind):
                guard !streaming, !hasErrors, diagnostics.errors.isEmpty, !tools.pending.contains(id) else { return }
                if kind == .query {
                    tools.refetch(id)
                    continue
                }
                guard let mutation = result.mutationStatements.first(where: { $0.statementId == id }) else { return }
                let node = result.toMutationNode(mutation, tools.context(next.snapshot, report: { diagnostics.log($0) }))
                guard diagnostics.errors.isEmpty else {
                    render(streaming: false, additional: diagnostics.issues)
                    return
                }
                commit(next)
                for event in events { onAction?(event) }
                let remaining = ActionPlan(steps: Array(plan.steps.dropFirst(index + 1)))
                tools.run(node) { [weak self] in self?.perform(remaining, form: form) }
                return
            case .openURL(let target):
                guard let url = Block.https(target.string), hostReady else { return }
                events.append(HostAction(.openURL(url), formName: form, formState: formState(form, next)))
            case .continueConversation(let text, let context):
                guard hostReady else { return }
                events.append(HostAction(.continueConversation(message: text.string, contextJSON: context?.description),
                                         formName: form, formState: formState(form, next)))
            case .custom(let name, let params):
                guard hostReady else { return }
                events.append(HostAction(.custom(name: name, paramsJSON: PropValue.record(params.entries.map { ($0.key, $0.value) }).description),
                                         formName: form, formState: formState(form, next)))
            default: return
            }
        }
        if diagnostics.errors.isEmpty { commit(next) }
        render(streaming: streaming, additional: diagnostics.issues)
        if !hasErrors { for event in events { onAction?(event) } }
    }

    private func commit(_ next: Store) {
        if next.snapshot != store.snapshot { revision += 1 }
        store = next
    }

    private func render(streaming: Bool, additional: [Issue] = []) {
        self.streaming = streaming
        store.initialize(defaults: result.stateDeclarations, persisted: .empty)
        let diagnostics = Diagnostics()
        issues = additional + result.meta.errors.filter { !streaming || $0.code != .noRoot }.map(Issue.init)
        if !streaming && !result.meta.incomplete && !hasErrors && result.meta.unresolved.isEmpty {
            issues += tools.sync(result, state: store.snapshot)
        }
        let root = result.evaluateRoot(tools.context(store.snapshot, report: { diagnostics.log($0) }))
        for issue in diagnostics.issues {
            if issue.code == "no-root" && (streaming || issues.contains(where: { $0.code == issue.code })) { continue }
            issues.append(issue)
        }
        blocks = []
        visited = 0
        layout = []
        if let root, let element = visit(root, path: "root", form: nil) {
            if case .group(_, let type, let children, _) = element, ["Card", "Form", "Column"].contains(type) {
                layout = children
            } else { layout = [element] }
        }
        if !streaming {
            if root == nil && !issues.contains(where: { $0.code == "no-root" }) { issues.append(Issue(code: "no-root", "Expected a root component.")) }
            if result.meta.incomplete { issues.append(Issue(code: "incomplete", "Incomplete program.")) }
            for name in result.meta.unresolved { issues.append(Issue(code: "unresolved", statementId: name, "Unresolved reference: \(name)")) }
        }
        onChange?()
    }

    private func visit(_ node: ElementNode, path: String, form: String?) -> Layout? {
        visited += 1
        guard visited <= 1024, blocks.count < 512 else {
            if visited == 1025 || blocks.count == 512 {
                issues.append(Issue("Document exceeds 512 controls or 1024 total nodes."))
                visited = 1025
            }
            return nil
        }
        func problem(_ message: String) { issues.append(Issue(statementId: node.statementId, message)) }
        if ["Card", "Form", "Row", "Column", "Stack", "Buttons"].contains(node.typeName) {
            let buttons = node.typeName == "Buttons"
            let childKey = buttons ? "buttons" : "children"
            var kind = node.typeName
            var spacing: CGFloat = 14
            var scope = form
            if kind == "Form", let name = node.props["name"], name.isString, !name.text.isEmpty { scope = name.text }
            if buttons || kind == "Stack" {
                let direction = node.props["direction"]?.text ?? ""
                if !streaming && !["", "row", "column"].contains(direction) {
                    problem("Expected row or column at " + path)
                }
                let row = direction == "row" || (buttons && direction.isEmpty)
                kind = row ? (buttons ? "ButtonRow" : "Row") : "VerticalStack"
                if buttons && row { spacing = min(spacing, 10) }
                let gaps: [String: CGFloat] = ["none": 0, "xs": 4, "s": 8, "m": 14, "l": 20, "xl": 28, "2xl": 36]
                if let gap = node.props["gap"]?.text, !gap.isEmpty {
                    if let points = gaps[gap] { spacing = points }
                    else if !streaming { problem("Invalid Stack gap at " + path) }
                }
            }
            var children: [Layout] = []
            for (i, child) in (node.props[childKey] ?? .null).array.enumerated() {
                if visited > 1024 { break }
                if case .element(let nested) = child.kind {
                    if buttons && nested.typeName != "Button" {
                        if !streaming { problem("Expected Button at " + path) }
                        continue
                    }
                    if let item = visit(nested, path: "\(path).\(i)", form: scope) { children.append(item) }
                } else if !streaming { problem("Expected a component at \(path).\(i)") }
            }
            return .group(path, kind, children, spacing: spacing)
        }
        let id = path + ":" + (node.statementId ?? node.typeName)
        var raw = node.props["value"] ?? .null
        let fieldName: String
        if let name = node.props["name"], name.isString, !name.text.isEmpty { fieldName = name.text }
        else { fieldName = node.statementId ?? id }
        let key: String
        var bound = false
        if case .binding(let binding) = raw.kind {
            key = binding.target
            bound = true
        } else { key = form.map { $0 + "/" + fieldName } ?? fieldName }
        if (node.typeName == "Input" || node.typeName == "TextArea") && raw == .null { raw = .string("") }
        if node.typeName == "Signature" && raw == .null { raw = .list([]) }
        var configured: ConfiguredView?
        if let component = custom[node.typeName] {
            let payload = PropValue.record(node.props.entries.map { ($0.key, $0.value) }).json().string
            do { configured = try component.decode(Data(payload.utf8)) }
            catch {
                if !streaming { problem("Invalid \(node.typeName) at \(id): \(error)") }
                return nil
            }
        }
        let block = Block(id: id, type: node.typeName, props: node.props, field: key,
                          value: store.get(key) ?? raw, partial: node.partial, custom: configured,
                          hostEnabled: onAction != nil, form: form, fieldName: fieldName, bound: bound)
        if !streaming {
            if let message = block.validation { problem(block.label + " — " + message) }
            if let issue = AnswerPanel(block)?.problem { problem(block.type + " " + issue) }
            switch block.type {
            case "Diagram" where Diagram(block) == nil:
                problem("Diagram needs a label and 1–128 valid marks.")
            case "Checkbox", "Toggle":
                if block.value != .bool(true) && block.value != .bool(false) {
                    problem(block.type + " needs a Boolean value.")
                }
            case "Input" where !block.value.isString, "TextArea" where !block.value.isString:
                problem(block.type + " needs a string value.")
            case "Signature" where !Strokes.valid(block.value):
                problem("Signature needs a list of strokes, [] until signed.")
            case "Highlight" where block["quote"].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
                problem("Highlight needs a quote.")
            case "Highlight" where !["", "info", "warning"].contains(block["tone"].text),
                 "Stamp" where !["", "positive", "negative", "neutral"].contains(block["tone"].text):
                problem("Unknown tone for " + block.type + ".")
            case "Area" where block.pins.isEmpty || !(1...100_000).contains(block["meters"].number ?? 0):
                problem("Area needs a label, a valid point and a radius from 1 to 100,000 meters.")
            case "LookAround" where block.pins.isEmpty:
                problem("LookAround needs a label and a valid point.")
            case "Select", "Segmented", "Radio":
                if !block.options.contains(block.value.text) || !block.value.isString || Set(block.options).count != block.options.count {
                    problem(block.type + " needs unique options and a matching value.")
                }
            case "DatePicker" where !block.value.isString || CalendarDay.date(block.value.text) == nil:
                problem("DatePicker needs a YYYY-MM-DD value.")
            case "Slider", "Stepper":
                if let range = block.bounds, let n = block.value.number, range.contains(n) { break }
                problem(block.type + " needs min < max and an in-range value.")
            case "Button" where block.action == nil && block["action"] != .null:
                if case .array = block["action"].kind { break }
                problem("Unsupported action. External actions require a host handler and HTTPS for URLs.")
            case "Map", "Route":
                if block.pins.count != block["pins"].array.count { problem("Invalid map pin at \(id)") }
                // No stops yet is fine: directions may still be loading. One stop cannot make a route.
                if block.type == "Route", block.pins.count == 1 { problem("Route needs at least two stops.") }
                if block.type == "Route", block.path.count != block["path"].array.count || block.path.count == 1 {
                    problem("Route path needs at least two [latitude, longitude] points.")
                }
            case "Gauge" where !(0...100).contains(block.value.number ?? -1): problem("Gauge must be 0–100.")
            case "Sparkline" where block["values"].array.count < 2 || block["values"].array.contains(where: { $0.number == nil }):
                problem("Sparkline needs at least two numbers.")
            case "Progress" where !(0...100).contains(block.value.number ?? -1): problem("Progress must be 0–100.")
            case "Table" where block["headers"].array.isEmpty || block["rows"].array.contains(where: { $0.array.count != block["headers"].array.count }):
                problem("Table rows must match the headers.")
            case _ where ChartData.types.contains(block.type):
                if let message = ChartData(block).problem { problem(message) }
            default: break
            }
        }
        blocks.append(block)
        return .leaf(block)
    }
}

extension AppleDocument {
    /// Reasons a document cannot provide a stable handoff.
    public enum ExportError: Error, Equatable {
        /// The chosen date has no such local hour, or a meeting field is invalid.
        case invalidMeeting
        /// The table index falls outside the current answer.
        case missingTable
        /// Wait for parsing and queries to finish, then resolve any diagnostics before exporting.
        case unsettled
        /// No metric in the current layout has the requested label.
        case missingMetric(String)
        /// More than one metric uses this label. Choose distinct labels in the source.
        case ambiguousMetric(String)
    }

    func requireSettled() throws {
        guard !streaming, !hasErrors, pendingTools.isEmpty, toolFailures.isEmpty else {
            throw ExportError.unsettled
        }
    }

    /// Copies only the named metrics from the current answer into a WidgetKit timeline entry.
    /// Use labels from a host-approved template. Never publish an unreviewed answer automatically.
    public func widgetEntry(title: String, primary: String, secondary: String? = nil,
                            date: Date = Date()) throws -> AnswerEntry {
        try requireSettled()
        func metric(_ label: String) throws -> AnswerEntry.Metric {
            let matches = blocks.filter { $0.type == "Metric" && $0.label == label && !$0.partial }
            guard let block = matches.first else { throw ExportError.missingMetric(label) }
            guard matches.count == 1 else { throw ExportError.ambiguousMetric(label) }
            return AnswerEntry.Metric(label: label, value: block.value.text)
        }
        return try AnswerEntry(date: date, title: title, primary: metric(primary), secondary: secondary.map(metric))
    }
}

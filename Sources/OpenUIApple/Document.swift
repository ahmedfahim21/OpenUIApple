import Foundation
import OpenUILang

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
    subscript(_ key: String) -> PropValue { props[key] ?? .null }
    var label: String { self["label"].text }
    var options: [String] { self["options"].array.map(\.text) }
    var pins: [Pin] { self["pins"].array.compactMap(Pin.init) }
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
                  case .continueConversation: return hostEnabled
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
        switch type {
        case "List": return self["items"].array.map { "•  " + $0.text }
        case "Map", "Route": return pins.map { "\($0.name)   \($0.latitude), \($0.longitude)" }
        case "Gauge": return [label + "   " + value.text + "%"]
        case "Sparkline": return [label + "   " + self["values"].array.map(\.text).joined(separator: " → ")]
        case "Progress": return [value.text + "%"]
        case "BarChart": return zip(self["labels"].array, self["values"].array).map { "\($0.text)   \($1.text)" }
        case "Table": return ([self["headers"]] + self["rows"].array).map { $0.array.map(\.text).joined(separator: "   |   ") }
        case "SoundHeader": return [self["text"].text, label]
        case "Divider": return ["────────────────────────"]
        case "Select", "Segmented", "Slider", "Stepper", "Metric": return [label + "   " + value.text]
        default: return [self["text"].text]
        }
    }
}

final class Diagnostics: @unchecked Sendable {
    private let lock = NSLock()
    private var messages: [String] = []
    func log(_ error: OpenUIError) { lock.withLock { messages.append(error.description) } }
    var errors: [String] { lock.withLock { messages } }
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
/// - ``prompt``
/// - ``finish()``
/// - ``reset()``
///
/// ### Inspecting a render
/// - ``onChange``
/// - ``state``
/// - ``nodes``
/// - ``errors``
/// - ``hasMap``
///
/// ### Creating a document
/// - ``pdf()``
@MainActor
public final class AppleDocument {
    private let tools: ToolSession
    /// Statement identifiers currently waiting for a query or mutation.
    ///
    /// Use these identifiers to show progress next to the affected controls. In Print quote, the price appears under the statement `quote`. The handler is named `price`. Compare against the statement name.
    ///
    /// ```swift
    /// let estimating = document.pendingTools.contains("quote")
    /// ```
    ///
    /// When the operation leaves this set, check ``toolFailures`` before treating it as successful.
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
    /// The built-in prompt extended with registered component names and host action permissions.
    ///
    /// Use these instructions when the document registers a custom component or a tool. For example, a model generating the Print quote program needs to know which handler calculates the price and which handler saves it.
    ///
    /// Send the instructions as trusted configuration and keep the user request separate. The host must still validate tool arguments and permissions. See ``AppleCatalog/prompt`` for the built-in catalog.
    public let prompt: String
    private var parser: StreamParser
    private var result: ParseResult
    private(set) var revision = 0

    func commitForm(_ values: [String: PropValue], revision: Int) throws {
        guard self.revision == revision, !streaming, pendingTools.isEmpty else {
            throw FormIssue("The answer changed. Open a fresh preview before applying edits.")
        }
        var next = store
        for (key, value) in values { next.set(key, value) }
        store = next
        if !values.isEmpty { render(streaming: false) }
    }

    private var store = Store()
    private(set) var layout: [Layout] = []
    private var visited = 0
    private(set) var blocks: [Block] = []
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
    /// A valid answer can still encounter a network error. Inspect ``toolFailures`` for registered operations and catch transport errors from ``consume(_:)``.
    public private(set) var errors: [String] = []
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
    /// Current bindings and local fields as JSON-formatted strings keyed by variable name or field ID.
    ///
    /// For a checked control bound to `$packed`, `state["$packed"] == "true"`.
    ///
    /// Use this snapshot to inspect a selection or restore context in your app. Strings retain their JSON quotation marks. Decode a value before using it as a Swift string.
    ///
    /// ```swift
    /// if let day = document.state["$day"] {
    ///     let selected = try JSONDecoder().decode(String.self, from: Data(day.utf8))
    ///     print(selected)
    /// }
    /// ```
    ///
    /// A snapshot may include private form data. Send only the fields needed by the receiving service.
    public var state: [String: String] {
        Dictionary(uniqueKeysWithValues: store.snapshot.entries.map { ($0.key, $0.value.description) })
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
    /// Use ``init(components:tools:onAction:)`` to supply host operations. See <doc:GettingStarted> to connect a controller.
    public convenience init() throws { try self.init(components: []) }

    /// Registers typed native components and opts into host events.
    ///
    /// Invalid or duplicate registrations throw before any program is evaluated.
    /// Host events are disabled until the stream finishes and all fields validate.
    ///
    /// Pass an empty component array if you only need to receive actions. Inspect each request before opening a destination or forwarding context.
    ///
    /// ```swift
    /// let document = try AppleDocument(components: []) { request in
    ///     if case .openURL(let address) = request {
    ///         print("Requested host", address.host ?? "unknown")
    ///     }
    /// }
    /// ```
    ///
    /// For a complete view registration, see ``NativeComponent``.
    public convenience init(components: [NativeComponent], onAction: ((HostAction) -> Void)? = nil) throws {
        try self.init(components: components, tools: [], onAction: onAction)
    }

    /// Creates a document with allowlisted query and mutation handlers.
    ///
    /// Use this initializer for answers that need a data source. Register the smallest set of operations the current user can access. Two registrations cannot share a tool name.
    ///
    /// The Print quote example registers a query to calculate a total and a mutation to save it. Changing the quantity reruns the query. Only a button press requests a save. See ``AppleTool`` for a typed handler and <doc:Examples> for the program.
    public init(components: [NativeComponent], tools registrations: [AppleTool], onAction: ((HostAction) -> Void)? = nil) throws {
        var registry: [String: NativeComponent] = [:]
        for item in components {
            guard item.name.wholeMatch(of: #/[A-Z][A-Za-z0-9_]*/#) != nil,
                  !AppleCatalog.names.contains(item.name), registry[item.name] == nil,
                  !["Action", "Query", "Mutation"].contains(item.name),
                  Set(item.arguments).count == item.arguments.count,
                  item.arguments.allSatisfy({ $0.wholeMatch(of: #/[A-Za-z][A-Za-z0-9_]*/#) != nil }) else {
                throw OpenUIError(source: .parser, code: .parseFailed, message: "Invalid or duplicate component: " + item.name)
            }
            registry[item.name] = item
        }
        tools = try ToolSession(registrations)
        custom = registry
        self.onAction = onAction
        let schema = AppleCatalog.spec(components)
        specJSON = schema.string
        let base = onAction == nil ? AppleCatalog.prompt : AppleCatalog.prompt.replacingOccurrences(
            of: "Only @Set and @Reset are allowed.", with: "Use @Set, @Reset, @OpenUrl with HTTPS or @ToAssistant.")
        var instructions = base
        if !registrations.isEmpty {
            instructions = base.replacingOccurrences(of: "Only @Set and @Reset are allowed.", with: "Use @Set and @Reset for local changes.")
            instructions += "\nUse Query(name, args, defaults) for reads. Run writes only by @Run on a named Mutation(name, args)."
            for tool in registrations { instructions += "\n" + tool.kind.rawValue + " " + tool.name + " — " + tool.description }
        }
        prompt = ([instructions] + components.map { $0.name + "(" + $0.arguments.joined(separator: ", ") + ") — " + $0.description }).joined(separator: "\n")
        library = try Library(json: schema)
        parser = library.stream()
        result = parser.finish()
        tools.changed = { [weak self] in self?.render(streaming: false) }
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
        result = parser.finish()
        blocks = []
        layout = []
        streaming = false
        errors = []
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
        result = parser.push(LangText(chunk))
        render(streaming: true)
    }

    func canRun(_ id: String) -> Bool {
        !streaming && errors.isEmpty && !tools.pending.contains(id)
    }

    var hostReady: Bool { !streaming && errors.isEmpty && onAction != nil }
    private var streaming = false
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
        if store.set(key, value) { render(streaming: streaming) }
    }

    func perform(_ plan: ActionPlan) {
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
                guard !streaming, errors.isEmpty, diagnostics.errors.isEmpty, !tools.pending.contains(id) else { return }
                if kind == .query {
                    tools.invalidate(id)
                    continue
                }
                guard let mutation = result.mutationStatements.first(where: { $0.statementId == id }) else { return }
                let node = result.toMutationNode(mutation, tools.context(next.snapshot, report: { diagnostics.log($0) }))
                guard diagnostics.errors.isEmpty else {
                    render(streaming: false, additional: diagnostics.errors)
                    return
                }
                store = next
                for event in events { onAction?(event) }
                let remaining = ActionPlan(steps: Array(plan.steps.dropFirst(index + 1)))
                tools.run(node) { [weak self] in self?.perform(remaining) }
                return
            case .openURL(let target):
                guard let url = Block.https(target.string), hostReady else { return }
                events.append(.openURL(url))
            case .continueConversation(let text, let context):
                guard hostReady else { return }
                events.append(.continueConversation(message: text.string, contextJSON: context?.description))
            default: return
            }
        }
        if diagnostics.errors.isEmpty { store = next }
        render(streaming: streaming, additional: diagnostics.errors)
        if errors.isEmpty { for event in events { onAction?(event) } }
    }

    private func render(streaming: Bool, additional: [String] = []) {
        revision += 1
        self.streaming = streaming
        store.initialize(defaults: result.stateDeclarations, persisted: .empty)
        let diagnostics = Diagnostics()
        errors = additional + result.meta.errors.map(\.description)
        if !streaming && !result.meta.incomplete && errors.isEmpty && result.meta.unresolved.isEmpty {
            errors += tools.sync(result, state: store.snapshot)
        }
        let root = result.evaluateRoot(tools.context(store.snapshot, report: { diagnostics.log($0) }))
        errors += diagnostics.errors
        blocks = []
        visited = 0
        layout = []
        if let root, let element = visit(root, path: "root") {
            if case .group(_, let type, let children, _) = element, ["Card", "Form", "Column"].contains(type) {
                layout = children
            } else { layout = [element] }
        }
        if !streaming {
            if root == nil { errors.append("Expected a root component.") }
            if result.meta.incomplete { errors.append("Incomplete program.") }
            for name in result.meta.unresolved { errors.append("Unresolved reference: \(name)") }
        }
        onChange?()
    }

    private func visit(_ node: ElementNode, path: String) -> Layout? {
        visited += 1
        guard visited <= 1024, blocks.count < 512 else {
            if visited == 1025 || blocks.count == 512 {
                errors.append("Document exceeds 512 controls or 1024 total nodes.")
                visited = 1025
            }
            return nil
        }
        if ["Card", "Form", "Row", "Column", "Stack", "Buttons"].contains(node.typeName) {
            let buttons = node.typeName == "Buttons"
            let childKey = buttons ? "buttons" : "children"
            var kind = node.typeName
            var spacing: CGFloat = 14
            if buttons || kind == "Stack" {
                let direction = node.props["direction"]?.text ?? ""
                if !streaming && !["", "row", "column"].contains(direction) {
                    errors.append("Expected row or column at " + path)
                }
                kind = direction == "row" || (buttons && direction.isEmpty) ? "Row" : "VerticalStack"
                let gaps: [String: CGFloat] = ["none": 0, "xs": 4, "s": 8, "m": 14, "l": 20, "xl": 28, "2xl": 36]
                if let gap = node.props["gap"]?.text, !gap.isEmpty {
                    if let points = gaps[gap] { spacing = points }
                    else if !streaming { errors.append("Invalid Stack gap at " + path) }
                }
            }
            var children: [Layout] = []
            for (i, child) in (node.props[childKey] ?? .null).array.enumerated() {
                if visited > 1024 { break }
                if case .element(let nested) = child.kind {
                    if buttons && nested.typeName != "Button" {
                        if !streaming { errors.append("Expected Button at " + path) }
                        continue
                    }
                    if let item = visit(nested, path: "\(path).\(i)") { children.append(item) }
                } else if !streaming { errors.append("Expected a component at \(path).\(i)") }
            }
            return .group(path, kind, children, spacing: spacing)
        }
        let id = path + ":" + (node.statementId ?? node.typeName)
        let raw = node.props["value"] ?? .null
        let key: String
        if case .binding(let binding) = raw.kind { key = binding.target }
        else { key = id }
        var configured: ConfiguredView?
        if let component = custom[node.typeName] {
            let payload = PropValue.record(node.props.entries.map { ($0.key, $0.value) }).json().string
            do { configured = try component.decode(Data(payload.utf8)) }
            catch {
                if !streaming { errors.append("Invalid \(node.typeName) at \(id): \(error)") }
                return nil
            }
        }
        let block = Block(id: id, type: node.typeName, props: node.props, field: key,
                          value: store.get(key) ?? raw, partial: node.partial, custom: configured, hostEnabled: onAction != nil)
        if !streaming {
            if let problem = block.validation { errors.append(block.label + " — " + problem) }
            switch block.type {
            case "Checkbox", "Toggle":
                if block.value != .bool(true) && block.value != .bool(false) {
                    errors.append(block.type + " needs a Boolean value.")
                }
            case "Input" where !block.value.isString:
                errors.append("Input needs a string value.")
            case "Select", "Segmented":
                if !block.options.contains(block.value.text) || !block.value.isString || Set(block.options).count != block.options.count {
                    errors.append(block.type + " needs unique options and a matching value.")
                }
            case "Slider", "Stepper":
                if let range = block.bounds, let n = block.value.number, range.contains(n) { break }
                errors.append(block.type + " needs min < max and an in-range value.")
            case "Button" where block.action == nil: errors.append("Unsupported action. External actions require a host handler and HTTPS for URLs.")
            case "Map", "Route":
                if block.pins.count != block["pins"].array.count { errors.append("Invalid map pin at \(id)") }
                if block.type == "Route", block.pins.count < 2 { errors.append("Route needs at least two stops.") }
            case "Gauge" where !(0...100).contains(block.value.number ?? -1): errors.append("Gauge must be 0–100.")
            case "Sparkline" where block["values"].array.count < 2 || block["values"].array.contains(where: { $0.number == nil }):
                errors.append("Sparkline needs at least two numbers.")
            case "Progress" where !(0...100).contains(block.value.number ?? -1): errors.append("Progress must be 0–100.")
            case "Table" where block["headers"].array.isEmpty || block["rows"].array.contains(where: { $0.array.count != block["headers"].array.count }):
                errors.append("Table rows must match the headers.")
            case "BarChart" where block["labels"].array.count != block["values"].array.count || block["values"].array.contains(where: { ($0.number ?? -1) < 0 }):
                errors.append("Each bar needs a label and nonnegative number.")
            default: break
            }
        }
        blocks.append(block)
        return .leaf(block)
    }
}

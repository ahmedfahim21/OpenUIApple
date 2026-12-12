import Foundation
import OpenUILang

// Property order defines the positional OpenUI Lang API.
private let schema = #"""
{
  "components":{
    "Checkbox":{"signature":"Checkbox(label: string, value: $binding<boolean>)"},
    "Input":{"signature":"Input(label: string, value: $binding<string>)"},
    "Select":{"signature":"Select(label: string, options: string[], value: $binding<string>)"}
  },
  "schema":{"$defs":{
    "Card":{"properties":{"children":{"type":"array"}}},
    "Form":{"properties":{"children":{"type":"array"}}},
    "Heading":{"properties":{"text":{"type":"string"}}},
    "Text":{"properties":{"text":{"type":"string"}}},
    "List":{"properties":{"items":{"type":"array"}}},
    "Table":{"properties":{"headers":{"type":"array"},"rows":{"type":"array"}}},
    "Checkbox":{"properties":{"label":{"type":"string"},"value":{}}},
    "Input":{"properties":{"label":{"type":"string"},"value":{}}},
    "Select":{"properties":{"label":{"type":"string"},"options":{"type":"array"},"value":{}}},
    "Button":{"properties":{"label":{"type":"string"},"action":{}}},
    "Progress":{"properties":{"value":{"type":"number"}}},
    "BarChart":{"properties":{"labels":{"type":"array"},"values":{"type":"array"}}},
    "Map":{"properties":{"pins":{"type":"array"}}}
  }}
}
"""#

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
    subscript(_ key: String) -> PropValue { props[key] ?? .null }
    var label: String { self["label"].text }
    var options: [String] { self["options"].array.map(\.text) }
    var pins: [Pin] { self["pins"].array.compactMap(Pin.init) }
    var action: ActionPlan? {
        guard !partial, case .action(let plan) = self["action"].kind,
              !plan.steps.isEmpty, plan.steps.allSatisfy({
                  switch $0 { case .set, .reset: return true; default: return false }
              }) else { return nil }
        return plan
    }
    var lines: [String] {
        switch type {
        case "List": return self["items"].array.map { "•  " + $0.text }
        case "Map": return pins.map { "\($0.name)   \($0.latitude), \($0.longitude)" }
        case "Progress": return [value.text + "%"]
        case "BarChart": return zip(self["labels"].array, self["values"].array).map { "\($0.text)   \($1.text)" }
        case "Table": return ([self["headers"]] + self["rows"].array).map { $0.array.map(\.text).joined(separator: "   |   ") }
        case "Select": return [label + "   " + value.text]
        default: return [self["text"].text]
        }
    }
}

private final class Diagnostics: @unchecked Sendable {
    private let lock = NSLock()
    private var messages: [String] = []
    func log(_ error: OpenUIError) { lock.withLock { messages.append(error.description) } }
    var errors: [String] { lock.withLock { messages } }
}

@MainActor
public final class AppleDocument {
    private let library: Library
    private var parser: StreamParser
    private var result: ParseResult
    private var store = Store()
    private(set) var blocks: [Block] = []
    public private(set) var errors: [String] = []
    public var onChange: (() -> Void)?
    public var nodes: [String] { blocks.map { "\($0.id)  \($0.type)" } }
    public var state: [String: String] {
        Dictionary(uniqueKeysWithValues: store.snapshot.entries.map { ($0.key, $0.value.description) })
    }
    public var hasMap: Bool { blocks.contains { !$0.pins.isEmpty } }

    public init() throws {
        library = try Library(json: LangText(schema))
        parser = library.stream()
        result = parser.finish()
    }

    public func reset() {
        parser = library.stream()
        store = Store()
        result = parser.finish()
        blocks = []
        errors = []
        onChange?()
    }

    public func push(_ chunk: String) {
        result = parser.push(LangText(chunk))
        render(streaming: true)
    }

    private var streaming = false
    public func finish() {
        result = parser.finish()
        render(streaming: false)
    }

    func edit(_ key: String, _ value: PropValue) {
        if store.set(key, value) { render(streaming: streaming) }
    }

    func perform(_ plan: ActionPlan) {
        let diagnostics = Diagnostics()
        var next = store
        for step in plan.steps {
            switch step {
            case .set(let key, let expression):
                let ctx = EvaluationContext(state: next.snapshot, reportError: { diagnostics.log($0) })
                next.set(key, result.evaluate(expression, ctx))
            case .reset(let keys):
                for key in keys { next.set(key, result.stateDeclarations[key] ?? .null, pristine: true) }
            default: return
            }
        }
        if diagnostics.errors.isEmpty { store = next }
        render(streaming: streaming, additional: diagnostics.errors)
    }

    private func render(streaming: Bool, additional: [String] = []) {
        self.streaming = streaming
        store.initialize(defaults: result.stateDeclarations, persisted: .empty)
        let diagnostics = Diagnostics()
        let root = result.evaluateRoot(EvaluationContext(state: store.snapshot, reportError: { diagnostics.log($0) }))
        errors = additional + result.meta.errors.map(\.description) + diagnostics.errors
        if !result.queryStatements.isEmpty || !result.mutationStatements.isEmpty {
            errors.append("Remote queries and mutations are unsupported.")
        }
        blocks = []
        if let root { visit(root, path: "root") }
        if !streaming {
            if root == nil { errors.append("Expected a root component.") }
            if result.meta.incomplete { errors.append("Incomplete program.") }
            for name in result.meta.unresolved { errors.append("Unresolved reference: \(name)") }
        }
        onChange?()
    }

    private func visit(_ node: ElementNode, path: String) {
        guard blocks.count < 512 else {
            if errors.last != "Limit of 512 visible components exceeded." {
                errors.append("Limit of 512 visible components exceeded.")
            }
            return
        }
        if node.typeName == "Card" || node.typeName == "Form" {
            for (i, child) in (node.props["children"] ?? .null).array.enumerated() {
                if case .element(let nested) = child.kind {
                    visit(nested, path: "\(path).\(i)")
                } else if !streaming { errors.append("Expected a component at \(path).\(i)") }
            }
            return
        }
        let id = path + ":" + (node.statementId ?? node.typeName)
        let raw = node.props["value"] ?? .null
        let key: String
        if case .binding(let binding) = raw.kind { key = binding.target }
        else { key = id }
        let block = Block(id: id, type: node.typeName, props: node.props, field: key,
                          value: store.get(key) ?? raw, partial: node.partial)
        if !streaming {
            switch block.type {
            case "Checkbox" where block.value != .bool(true) && block.value != .bool(false):
                errors.append("Checkbox needs a Boolean value.")
            case "Input" where !block.value.isString:
                errors.append("Input needs a string value.")
            case "Select" where !block.options.contains(block.value.text) || !block.value.isString || Set(block.options).count != block.options.count:
                errors.append("Select needs unique options and a matching value.")
            case "Button" where block.action == nil: errors.append("Only @Set and @Reset actions are supported.")
            case "Map" where block.pins.count != block["pins"].array.count: errors.append("Invalid map pin at \(id)")
            case "Progress" where !(0...100).contains(block.value.number ?? -1): errors.append("Progress must be 0–100.")
            case "Table" where block["headers"].array.isEmpty || block["rows"].array.contains(where: { $0.array.count != block["headers"].array.count }):
                errors.append("Table rows must match the headers.")
            case "BarChart" where block["labels"].array.count != block["values"].array.count || block["values"].array.contains(where: { ($0.number ?? -1) < 0 }):
                errors.append("Each bar needs a label and nonnegative number.")
            default: break
            }
        }
        blocks.append(block)
    }
}

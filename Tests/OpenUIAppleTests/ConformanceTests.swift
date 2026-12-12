// The OpenUI Lang 1.0 conformance fixtures (spec/language.md, Appendix B), copied into Fixtures by
// scripts/sync-fixtures.sh. Level 1 streams each program through AppleDocument and compares the
// evaluated tree, errors, references and state. Level 2 mounts the program in an AnswerView, clicks
// the real NSButtons and types into the real NSTextFields, then compares host events, state and tool
// calls. The comparison rules follow spec/fixtures/1.0/README.md and lang-core's runners.
import AppKit
import Foundation
import OpenUILang
import Testing
@testable import OpenUIApple

/// A JSON value compared structurally. Numbers compare as doubles, as in JavaScript.
indirect enum JSON: Equatable, CustomStringConvertible {
    case null, bool(Bool), number(Double), string(String), array([JSON]), object([String: JSON])

    init(_ any: Any?) {
        switch any {
        case nil, is NSNull: self = .null
        case let n as NSNumber where CFGetTypeID(n) == CFBooleanGetTypeID(): self = .bool(n.boolValue)
        case let n as NSNumber: self = .number(n.doubleValue)
        case let s as String: self = .string(s)
        case let a as [Any]: self = .array(a.map { JSON($0) })
        case let o as [String: Any]: self = .object(o.mapValues { JSON($0) })
        default: self = .string(String(describing: any))
        }
    }

    init(text: String) throws {
        self.init(try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]))
    }

    subscript(key: String) -> JSON {
        if case .object(let o) = self { return o[key] ?? .null }
        return .null
    }

    var array: [JSON] { if case .array(let a) = self { return a }; return [] }
    var object: [String: JSON] { if case .object(let o) = self { return o }; return [:] }

    var description: String {
        switch self {
        case .null: return "null"
        case .bool(let b): return String(b)
        case .number(let n): return n == n.rounded() && abs(n) < 1e15 ? String(Int(n)) : String(n)
        case .string(let s):
            let data = try? JSONSerialization.data(withJSONObject: s, options: [.fragmentsAllowed, .withoutEscapingSlashes])
            return data.map { String(decoding: $0, as: UTF8.self) } ?? "\"" + s + "\""
        case .array(let a): return "[" + a.map(\.description).joined(separator: ",") + "]"
        case .object(let o): return "{" + o.keys.sorted().map { "\(JSON.string($0)):\(o[$0]!)" }.joined(separator: ",") + "}"
        }
    }
}

struct FixtureCase: CustomTestStringConvertible, Sendable {
    let id: String
    let url: URL
    var testDescription: String { id }

    func file(_ name: String) -> String? { try? String(contentsOf: url.appendingPathComponent(name), encoding: .utf8) }
}

enum Fixtures {
    static let root = Bundle.module.resourceURL!.appendingPathComponent("Fixtures/openui-1.0")
    static let libraryText = try! String(contentsOf: root.appendingPathComponent("library.json"), encoding: .utf8)
    static let library = try! JSON(text: libraryText)

    static let cases: [FixtureCase] = {
        let manager = FileManager.default
        let areas = (try? manager.contentsOfDirectory(atPath: root.path)) ?? []
        return areas.sorted().flatMap { area -> [FixtureCase] in
            let folder = root.appendingPathComponent(area)
            guard let names = try? manager.contentsOfDirectory(atPath: folder.path) else { return [] }
            return names.sorted().compactMap { name in
                let url = folder.appendingPathComponent(name)
                let marker = ["expected.json", "validation.json"].contains { manager.fileExists(atPath: url.appendingPathComponent($0).path) }
                return marker ? FixtureCase(id: area + "/" + name, url: url) : nil
            }
        }
    }()

    static var interactionCases: [FixtureCase] { cases.filter { $0.file("interactions.json") != nil } }

    /// Parameter names of each custom action, in positional order.
    static let actionParams: [String: [String]] = library["schema"]["actions"].object.mapValues { action in
        // JSONSerialization loses key order; library.json lists the order in the `required` array for every action here.
        action["params"]["required"].array.compactMap { if case .string(let s) = $0 { return s }; return nil }
    }

    @MainActor
    static func document(tools: [AppleTool] = [], onAction: ((HostAction) -> Void)? = nil) throws -> AppleDocument {
        let upper = LibraryFunction { args in .string((args["text"]?.text ?? "").uppercased()) }
        return try AppleDocument(schema: LangText(libraryText), prompt: "", components: [:], tools: tools,
                                 functions: ["Upper": upper], onAction: onAction)
    }
}

// MARK: - Level 1: programs

@MainActor
private struct ProgramCheck {
    let result: ParseResult

    func summarize(_ value: PropValue, _ ctx: EvaluationContext) -> JSON {
        switch value.kind {
        case .null: return .null
        case .bool(let b): return .bool(b)
        case .number(let n): return .number(n)
        case .string(let s): return .string(s.string)
        case .array(let a): return .array(a.items.map { summarize($0, ctx) })
        case .object(let o): return .object(Dictionary(o.entries.map { ($0.key, summarize($0.value, ctx)) }, uniquingKeysWith: { $1 }))
        case .element(let e):
            let props = e.props.entries.map { ($0.key, summarize($0.value, ctx)) }.filter { $0.1 != .null }
            return .object(["type": .string(e.typeName), "props": .object(Dictionary(props, uniquingKeysWith: { $1 }))])
        case .action(let plan): return .object(["actions": .array(plan.steps.map { action($0, ctx) })])
        case .binding(let r): return .object(["$binding": .string(r.target)])
        }
    }

    func action(_ step: ActionStep, _ ctx: EvaluationContext) -> JSON {
        func make(_ name: String, _ args: [JSON]) -> JSON { .object(["action": .string(name), "args": .array(args)]) }
        switch step {
        case .continueConversation(let message, let context):
            if let context, context != .null { return make("ToAssistant", [.string(message.string), summarize(context, ctx)]) }
            return make("ToAssistant", [.string(message.string)])
        case .openURL(let url): return make("OpenUrl", [.string(url.string)])
        case .set(let target, let ast): return make("Set", [.string(target), summarize(result.evaluate(ast, ctx), ctx)])
        case .reset(let targets): return make("Reset", targets.map { .string($0) })
        case .run(let id, _): return make("Run", [.string(id)])
        case .custom(let name, let params):
            let keys = Fixtures.actionParams[name] ?? params.keys
            return make(name, keys.map { summarize(params[$0] ?? .null, ctx) })
        case .unknown(let value): return summarize(value, ctx)
        }
    }

    /// The canonical result at stream end. No query has returned: queries read their defaults, mutations are idle.
    func actual(statements: [String]?) -> [String: JSON] {
        var store = Store()
        _ = store.initialize(defaults: result.stateDeclarations, persisted: .empty)
        let sink = Diagnostics()
        let ctx = EvaluationContext(state: store.snapshot, reportError: { sink.log($0) })
        let tree = result.evaluateRoot(ctx)
        let errors = result.meta.errors + sink.errors
        func optional(_ s: String?) -> JSON { s.map { .string($0) } ?? .null }
        var out: [String: JSON] = [
            "root": tree.map { summarize(PropValue(.element($0)), ctx) } ?? .null,
            "errors": .array(errors.map { .object(["code": .string($0.code.rawValue), "statementId": optional($0.statementId)]) }),
            "errorObjects": .array(errors.map {
                .object(["source": .string($0.source.rawValue), "code": .string($0.code.rawValue), "statementId": optional($0.statementId),
                         "component": optional($0.component), "path": optional($0.path.flatMap { $0.isEmpty ? nil : $0 })])
            }),
            "unresolved": .array(result.meta.unresolved.map { .string($0) }),
            "orphans": .array(result.meta.orphaned.map { .string($0) }),
            "incomplete": .bool(result.meta.incomplete),
            "state": summarize(PropValue(.object(result.stateDeclarations)), ctx)
        ]
        if let statements { out["statements"] = .array(statements.map { .string($0) }) }
        return out
    }
}

/// Each expected entry claims its own actual entry that agrees on the keys it lists. Entries listing more keys go first.
func claims(_ expected: [JSON], _ actual: [JSON]) -> Bool {
    var pool = actual
    for entry in expected.sorted(by: { $0.object.count > $1.object.count }) {
        guard let index = pool.firstIndex(where: { candidate in entry.object.allSatisfy { candidate[$0.key] == $0.value } }) else { return false }
        pool.remove(at: index)
    }
    return true
}

func asSet(_ value: JSON) -> Set<String> { Set(value.array.map(\.description)) }

@MainActor
func compareProgram(_ expected: JSON, _ actual: [String: JSON]) -> [String] {
    var diffs: [String] = []
    let want = expected.object
    func diff(_ key: String) { diffs.append("\(key): expected \(want[key] ?? .null), got \(actual[key] ?? .null)") }
    if (want["root"] ?? .null) != actual["root"] { diff("root") }
    let wantErrors = (want["errors"] ?? .array([])).array, gotErrors = actual["errors"]!.array
    if wantErrors.count != gotErrors.count || !claims(wantErrors, gotErrors) { diff("errors") }
    if asSet(want["unresolved"] ?? .array([])) != asSet(actual["unresolved"]!) { diff("unresolved") }
    if asSet(want["orphans"] ?? .array([])) != asSet(actual["orphans"]!) { diff("orphans") }
    if (want["incomplete"] ?? .bool(false)) != actual["incomplete"] { diff("incomplete") }
    if let state = want["state"], state != actual["state"] { diff("state") }
    if let statements = want["statements"], statements != actual["statements"] { diff("statements") }
    if let objects = want["errorObjects"], !claims(objects.array, actual["errorObjects"]!.array) { diff("errorObjects") }
    return diffs
}

func statementNames(_ source: String) -> [String] {
    source.split(separator: "\n").compactMap { line in
        line.firstMatch(of: #/^(\$?\w+)\s*=(?!=)/#).map { String($0.1) }
    }
}

@MainActor
func runProgram(_ fixture: FixtureCase) throws -> [String] {
    if let text = fixture.file("validation.json") {
        return try JSON(text: text)["cases"].array.enumerated().compactMap { index, item in
            let rules = try? PropValue(json: LangText(item["rules"].description))
            let value = try? PropValue(json: LangText(item["value"].description))
            let error = validate(value ?? .null, parseStructuredRules(rules ?? .null))
            return (error == nil) == (item["valid"] == .bool(true)) ? nil : "validation case \(index): \(item["rules"]) \(item["value"]) gave \(error ?? "no error")"
        }
    }
    let expected = try JSON(text: fixture.file("expected.json")!)
    if let chunks = fixture.file("chunks.json") {
        let pieces = try JSON(text: chunks).array.compactMap { if case .string(let s) = $0 { return s }; return nil }
        let streamed = try Fixtures.document()
        for piece in pieces { streamed.push(piece) }
        streamed.finish()
        let batch = try Fixtures.document()
        batch.push(pieces.joined())
        batch.finish()
        return compareProgram(expected, ProgramCheck(result: streamed.result).actual(statements: nil)).map { "streamed " + $0 }
            + compareProgram(expected, ProgramCheck(result: batch.result).actual(statements: nil)).map { "batch " + $0 }
    }
    let document = try Fixtures.document()
    document.push(fixture.file("input.oui")!)
    document.finish()
    guard let patch = fixture.file("patch.oui") else {
        return compareProgram(expected, ProgramCheck(result: document.result).actual(statements: nil))
    }
    document.applyPatch(patch)
    return compareProgram(expected, ProgramCheck(result: document.result).actual(statements: statementNames(document.source)))
}

// MARK: - Level 2: interactions through AppKit

private func find<T: NSView>(_ type: T.Type, in root: NSView, where accept: (T) -> Bool = { _ in true }) -> T? {
    if let match = root as? T, accept(match) { return match }
    for child in root.subviews { if let found = find(type, in: child, where: accept) { return found } }
    return nil
}

private func row(_ statement: String, in root: NSView) -> NSView? {
    find(NSView.self, in: root) { $0.identifier?.rawValue.hasSuffix(":" + statement) == true }
}

@MainActor
func runInteractions(_ fixture: FixtureCase) async throws -> [String] {
    _ = NSApplication.shared
    let program = fixture.file("input.oui")!
    let spec = try JSON(text: fixture.file("interactions.json")!)
    let steps = spec["interactions"].array, expected = spec["expected"]

    // Tools named in the case are registered with the program. A step sets the result later calls return.
    final class Results { var byTool: [String: JSON] = [:]; var calls: [JSON] = [] }
    let results = Results()
    var names: [String] = []
    for step in steps { if case .string(let name) = step["tool"], !names.contains(name) { names.append(name) } }
    let tools = names.map { name in
        let mutation = program.contains("Mutation(\"\(name)\"")
        return AppleTool(name: name, kind: mutation ? .mutation : .query, description: "") { args in
            results.calls.append(.object(["tool": .string(name), "args": (try? JSON(text: args.json().string)) ?? .null]))
            return try PropValue(json: LangText((results.byTool[name] ?? .null).description))
        }
    }
    var index = 0
    while index < steps.count, case .string(let name) = steps[index]["tool"] {
        results.byTool[name] = steps[index]["result"]
        index += 1
    }

    var events: [JSON] = []
    let document = try Fixtures.document(tools: tools) { event in events.append((try? JSON(text: event.json)) ?? .null) }
    let view = AnswerView()
    document.onChange = { [weak document] in if let document { view.display(document) } }
    defer { document.onChange = nil }
    func settle() async throws {
        for _ in 0..<5 { await Task.yield() }
        for _ in 0..<250 where !document.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(2)) }
        for _ in 0..<5 { await Task.yield() }
    }
    document.push(program)
    document.finish()
    try await settle()

    var diffs: [String] = []
    while index < steps.count {
        let step = steps[index]
        index += 1
        if case .string(let name) = step["tool"] {
            results.byTool[name] = step["result"]
            continue
        }
        if case .string(let statement) = step["click"] {
            guard let host = row(statement, in: view),
                  let button = find(NSButton.self, in: host, where: { !($0 is NSPopUpButton) }) else {
                diffs.append("nothing rendered for \(statement)")
                break
            }
            button.performClick(nil)
        } else {
            let pair = step["type"].array
            guard pair.count == 2, case .string(let statement) = pair[0], case .string(let text) = pair[1],
                  let host = row(statement, in: view),
                  let field = find(NSTextField.self, in: host, where: { $0.isEditable }) else {
                diffs.append("nothing rendered for \(step["type"])")
                break
            }
            field.stringValue = text
            field.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: field))
        }
        try await settle()
    }

    // Each expected event is compared on the keys it lists. Null means absent or null.
    let wantEvents = expected["events"].array
    let eventsMatch = wantEvents.count == events.count
        && zip(wantEvents, events).allSatisfy { want, got in want.object.allSatisfy { got[$0.key] == $0.value } }
    if !eventsMatch { diffs.append("events: expected \(JSON.array(wantEvents)), got \(JSON.array(events))") }
    for (key, want) in expected["state"].object {
        let got = try document.state[key].map { try JSON(text: $0) } ?? .null
        if got != want { diffs.append("state \(key): expected \(want), got \(got)") }
    }
    // Consecutive identical calls count once.
    let calls = results.calls.enumerated().filter { $0.offset == 0 || $0.element != results.calls[$0.offset - 1] }.map(\.element)
    if case .array(let wantCalls) = expected["toolCalls"], wantCalls != calls {
        diffs.append("toolCalls: expected \(JSON.array(wantCalls)), got \(JSON.array(calls))")
    }
    if !diffs.isEmpty && !document.errors.isEmpty { diffs.append("document issues: " + document.errors.joined(separator: "; ")) }
    return diffs
}

// MARK: - Registration

@MainActor
@Suite(.serialized)
struct ConformanceTests {
    @Test("Level 1: program", arguments: Fixtures.cases)
    func program(_ fixture: FixtureCase) throws {
        let diffs = try runProgram(fixture)
        #expect(diffs.isEmpty, Comment(rawValue: fixture.id + "\n" + diffs.joined(separator: "\n")))
    }

    @Test func plainActionListsStayInert() throws {
        _ = NSApplication.shared
        var events: [HostAction] = []
        let document = try AppleDocument(components: []) { events.append($0) }
        let view = AnswerView()
        document.push("$saved = false\nroot = Button(\"Save\", [@Set($saved, true), ")
        document.push("@ToAssistant(\"Saved\")])")
        document.finish()
        view.display(document)
        let button = try #require(find(NSButton.self, in: view))
        #expect(document.errors.isEmpty)
        #expect(document.blocks.first?["action"].array.count == 2)
        #expect(!button.isEnabled)
        button.performClick(nil)
        #expect(document.state == ["$saved": "false"])
        #expect(events.isEmpty)
    }

    @Test("Level 2: interactions through AnswerView", arguments: Fixtures.interactionCases)
    func interactions(_ fixture: FixtureCase) async throws {
        let diffs = try await runInteractions(fixture)
        #expect(diffs.isEmpty, Comment(rawValue: fixture.id + "\n" + diffs.joined(separator: "\n")))
    }

    @Test func everyFixtureIsDiscovered() {
        #expect(Fixtures.cases.count == 59)
        #expect(Fixtures.interactionCases.count == 12)
    }
}

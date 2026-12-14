import Foundation
import OpenUILang
import Testing
import os
@testable import OpenUIApple

@MainActor struct FunctionTests {
    func fixture(_ name: String) throws -> PropValue {
        let file = try #require(Bundle.module.resourceURL).appendingPathComponent("Fixtures/intelligent/\(name).json")
        return try PropValue(json: LangText(String(contentsOf: file, encoding: .utf8)))
    }

    @Test func customFunctionsValidateAndRecalculate() throws {
        let days = AppleFunction("WorkDays", parameters: [.init("weeks", .number)], returns: .number,
                                 description: "Five work days per week") { args in
            guard case .number(let n)? = args["weeks"]?.kind else { throw CocoaError(.coderInvalidValue) }
            return .number(n * 5)
        }
        let doc = try AppleDocument(functions: [days])
        doc.push("$weeks = 3\nroot = Metric(\"Working days\", @WorkDays($weeks))")
        doc.finish()
        #expect(doc.blocks.first?.value == .number(15))
        doc.applyPatch("$weeks = 4")
        #expect(doc.blocks.first?.value == .number(20))
        #expect(doc.prompt.contains("@WorkDays(weeks: number)"))
        doc.reset()
        doc.push(#"root = Metric("Days", @WorkDays("bad"))"#)
        doc.finish()
        #expect(doc.issues.contains { $0.code == "type-mismatch" })
        #expect(throws: RegistrationError.self) { try AppleDocument(functions: [days,days]) }
        for name in ["Round", "Percent", "Metric", "Set"] {
            let alias = AppleFunction(name, parameters: [], returns: .any, description: "") { _ in .null }
            #expect(throws: RegistrationError.self) { try AppleDocument(functions: [alias]) }
        }
    }

    @Test func libraryParity() throws {
        let upstream = try fixture("expected-spec")
        let local = try PropValue(json: LangText(AppleDocument().specJSON))
        func fields(_ value: PropValue, _ key: String) throws -> PropValue {
            guard case .object(let object) = value.kind else { throw CocoaError(.coderInvalidValue) }
            return try #require(object[key])
        }
        for key in ["functions", "schema"] {
            let expected = try fields(upstream, key), actual = try fields(local, key)
            let left = try key == "schema" ? fields(expected, "functions") : expected
            let right = try key == "schema" ? fields(actual, "functions") : actual
            let expectedJSON = left.json().string.replacingOccurrences(of: #""Toggle":"#, with: #""ToggleItem":"#)
                .replacingOccurrences(of: "Toggle(", with: "ToggleItem(")
            #expect(expectedJSON == right.json().string)
        }
        let defs = try fields(fields(local, "schema"), "$defs")
        let other = try fields(fields(upstream, "schema"), "$defs")
        // Argument order matters for positional calls, even when property names match.
        let signatures = [
            "Badge": ("text", "text color icon"),
            "Button": ("label action", "label action variant color size icon disabled block"),
            "Card": ("children", "children variant gap padding"),
            "Checkbox": ("label value", "checked label lineThrough rules"),
            "DatePicker": ("label value", "value label min max rules"),
            "Divider": ("", ""),
            "Flashcard": ("front back hint value", "front back hint"),
            "Form": ("children name", "children"),
            "Input": ("label value rules", "value label type placeholder rules"),
            "List": ("items", "items marker timeline"),
            "Row": ("children", "children gap align justify wrap"),
            "Select": ("label options value", "value options label placeholder rules"),
            "Slider": ("label min max value", "value min max step label unit marks"),
            "Table": ("headers rows", "columns rows"),
            "Text": ("text", "text size color weight italic lineThrough tabularNums maxLines"),
            "TextArea": ("label value", "value label placeholder rows rules")
        ]
        guard case .object(let components) = defs.kind, case .object(let reference) = other.kind else {
            Testing.Issue.record("Missing component schemas"); return
        }
        let shared = Set(components.keys).intersection(reference.keys)
        #expect(shared == Set(signatures.keys))
        for name in shared {
            let (apple, intelligent) = try #require(signatures[name])
            guard case .object(let lhs) = try fields(components[name]!, "properties").kind,
                  case .object(let rhs) = try fields(reference[name]!, "properties").kind else {
                Testing.Issue.record("Missing properties for \(name)")
                continue
            }
            #expect(lhs.keys.joined(separator: " ") == apple)
            #expect(rhs.keys.joined(separator: " ") == intelligent)
        }
    }

    @Test func replayTypeScriptCalls() throws {
        guard case .object(let recording) = try fixture("calls").kind else { throw CocoaError(.coderInvalidValue) }
        let clock = try #require(recording["clock"]?.number)
        let cases = try #require(recording["cases"]?.array)
        var names = Set<String>()
        let draws = OSAllocatedUnfairLock(initialState: ArraySlice<Double>())
        var libraries = [String: Library]()
        for row in cases {
            guard case .object(let pair) = row.kind else { throw CocoaError(.coderInvalidValue) }
            let name = try #require(pair["function"]?.text)
            names.insert(name == "Toggle" ? "ToggleItem" : name)
            let zone = pair["zone"]?.text ?? "UTC"
            if libraries[zone] == nil {
                let environment = FunctionEnvironment(clock: { Date(timeIntervalSince1970: clock/1000) },
                    timeZone: try #require(TimeZone(identifier: zone)), random: { draws.withLock { $0.popFirst() ?? .nan } })
                let functions = FunctionRegistry([], environment: environment)
                libraries[zone] = try Library(json: AppleCatalog.spec([], actions: [], functions: functions),
                                              functions: functions.implementations)
            }
            draws.withLock { $0 = ArraySlice(pair["draws"]?.array.compactMap(\.number) ?? []) }
            let source = try #require(pair["source"]?.text).replacingOccurrences(of: "root = Probe(", with: "root = Metric(\"Probe\", ")
            let parsed = try #require(libraries[zone]).parse(LangText(source.replacingOccurrences(of: "@Toggle(", with: "@ToggleItem(")))
            let root = parsed.evaluateRoot(.init(state: parsed.stateDeclarations))
            #expect(parsed.meta.errors.isEmpty, "\(source)")
            // The pinned Swift runtime rejects null members of number[] before dispatch.
            // The JS reference drops them. Assert this boundary instead of skipping the case.
            if name == "Stats", pair["args"] == .list([.list([.null])]) {
                #expect(root?.props["value"] == .null)
                #expect(pair["value"] != .null)
                continue
            }
            #expect(root?.props["value"] == pair["value"], "\(source) expected \(String(describing: pair["value"])) got \(String(describing: root?.props["value"]))")
            #expect(draws.withLock { $0.isEmpty })
        }
        #expect(names == Set(IntelligentFunctions.calls.keys))
        #expect(names.count == 59)
    }
}

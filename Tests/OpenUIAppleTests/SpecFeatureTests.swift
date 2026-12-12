import AppKit
import Testing
@testable import OpenUIApple

@MainActor
@Suite(.serialized)
struct SpecFeatureTests {
    @Test func namedFormSendsItsFieldsWithTheEvent() throws {
        var events: [HostAction] = []
        let doc = try AppleDocument(components: []) { events.append($0) }
        doc.push("""
        $plan = "Pro"
        root = Card([Form([email, seats, send], "signup"), note])
        email = Input("Email", "")
        seats = Stepper("Seats", 1, 20, 3)
        send = Button("Send", @ToAssistant("Sign up", {source: "pricing"}))
        note = Input("Note", "")
        """)
        doc.finish()
        #expect(doc.errors.isEmpty)
        let email = try #require(doc.blocks.first { $0.fieldName == "email" })
        #expect(email.form == "signup" && email.field == "signup/email" && !email.bound)
        doc.edit(email.field, .string("a@b.co"))
        doc.edit("note", .string("rush"))
        doc.perform(try #require(doc.blocks.first { $0.type == "Button" }?.action), form: "signup")
        let event = try #require(events.first)
        #expect(event.request == .continueConversation(message: "Sign up", contextJSON: #"{"source":"pricing"}"#))
        #expect(event.formName == "signup")
        #expect(event.formStateJSON == #"{"signup":{"email":{"value":"a@b.co","componentType":"input"}}}"#)
        #expect(event.json == #"{"type":"continue_conversation","humanFriendlyMessage":"Sign up","params":{"context":{"source":"pricing"}},"formName":"signup","formState":{"signup":{"email":{"value":"a@b.co","componentType":"input"}}}}"#)
        #expect(doc.state == ["$plan": "\"Pro\"", "signup/email": "\"a@b.co\"", "note": "\"rush\""])
    }

    @Test func pageLevelEventCarriesVariablesAndFields() throws {
        var events: [HostAction] = []
        let doc = try AppleDocument(components: []) { events.append($0) }
        doc.push("$note = \"old\"\nroot = Card([memo, send])\nmemo = Input(\"Memo\", \"\")\nsend = Button(\"Send\", Action([@Set($note, \"new\"), @OpenUrl(\"https://example.com/a\")]))")
        doc.finish()
        doc.edit("memo", .string("hi"))
        doc.perform(try #require(doc.blocks.last?.action))
        #expect(events.count == 1 && events[0].formName == nil)
        #expect(events[0].formStateJSON == #"{"$note":"new","memo":{"value":"hi","componentType":"input"}}"#)
        #expect(events[0].json.hasPrefix(#"{"type":"open_url","humanFriendlyMessage":"","params":{"url":"https://example.com/a"}"#))
    }

    @Test func customActionsNeedRegistrationAndAHandler() throws {
        let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text to the clipboard")
        var events: [HostAction] = []
        let doc = try AppleDocument(components: [], tools: [], actions: [copy]) { events.append($0) }
        #expect(doc.prompt.contains("@CopyToClipboard(text) — Copies text to the clipboard"))
        #expect(doc.prompt.contains("Custom actions: @CopyToClipboard."))
        doc.push(#"root = Button("Copy", @CopyToClipboard("INV-204"))"#)
        doc.finish()
        #expect(doc.errors.isEmpty)
        doc.perform(try #require(doc.blocks.first?.action))
        #expect(events.map(\.request) == [.custom(name: "CopyToClipboard", paramsJSON: #"{"text":"INV-204"}"#)])
        #expect(throws: RegistrationError(name: "CopyToClipboard", reason: "Custom actions need an onAction handler")) {
            try AppleDocument(components: [], tools: [], actions: [copy])
        }
        #expect(throws: RegistrationError.self) { try AppleDocument(components: [], tools: [], actions: [CustomAction("Set", parameters: [], description: "")]) { _ in } }
        let plain = try AppleDocument()
        plain.push(#"root = Button("Copy", @CopyToClipboard("x"))"#)
        plain.finish()
        #expect(plain.issues.contains { $0.code == "unknown-function" || $0.code == "renderer" })
    }

    @Test func patchReplacesStatementsAndKeepsEdits() throws {
        let doc = try AppleDocument()
        let view = AnswerView()
        doc.onChange = { [weak doc] in if let doc { view.display(doc) } }
        doc.push("""
        $nights = 4
        root = Card([stay, total, old])
        stay = Stepper("Nights", 1, 14, $nights)
        total = Metric("Total", $nights * 120)
        old = Text("Remove me")
        """)
        doc.finish()
        doc.edit("$nights", .number(6))
        let stepper = try #require(view.stack.arrangedSubviews.first)
        doc.applyPatch("Here is the change:\n```openui\nroot = Card([stay, total])\ntotal = Metric(\"Total\", $nights * 140)\n```")
        #expect(doc.errors.isEmpty)
        #expect(doc.blocks.map(\.type) == ["Stepper", "Metric"])
        #expect(doc.blocks.last?.value.number == 840)
        #expect(try doc.value("$nights", as: Int.self) == 6)
        #expect(view.stack.arrangedSubviews.first === stepper)
        #expect(!doc.source.contains("Remove me"))
    }

    @Test func queryResultsLeaveAnOpenFormApplicable() async throws {
        let quote = AppleTool("quote", kind: .query, description: "Quote") { (args: [String: Int]) in (args["n"] ?? 0) * 10 }
        let doc = try AppleDocument(components: [], tools: [quote])
        doc.push("$name = \"Kai\"\nprice = Query(\"quote\", {n: 2}, 0)\nroot = Form([Input(\"Name\", $name), Metric(\"Price\", price)])")
        doc.finish()
        let form = try doc.makeForm()
        for _ in 0..<200 where !doc.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(2)) }
        #expect(doc.blocks.last?.value.number == 20)
        try #require(form.pdf.page(at: 0)?.annotations.first).widgetStringValue = "Mira"
        try form.apply()
        #expect(try doc.value("$name", as: String.self) == "Mira")
    }

    @Test func issuesKeepCodesAndStatements() throws {
        let doc = try AppleDocument()
        doc.push("root = Card([gauge, missing])\ngauge = Gauge(\"Load\", 140)")
        doc.finish()
        #expect(doc.issues.contains(Issue(statementId: "gauge", "Gauge must be 0–100.")))
        #expect(doc.issues.contains { $0.code == "unresolved" && $0.statementId == "missing" })
        #expect(doc.errors.contains("Gauge must be 0–100."))
    }
}

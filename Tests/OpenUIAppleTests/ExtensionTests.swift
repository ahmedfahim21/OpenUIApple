import AppKit
import PDFKit
import Testing
@testable import OpenUIApple

@MainActor
struct ExtensionTests {
    struct Score: Decodable { let points: Int }
    var score: NativeComponent {
        NativeComponent("Score", arguments: ["points"], description: "Score in points",
            make: { NSTextField(labelWithString: "") },
            update: { (field: NSTextField, value: Score) in field.stringValue = "\(value.points) pts" },
            pdfText: { "\($0.points) points" })
    }

    @Test func customViewIdentityAndExport() throws {
        _ = NSApplication.shared
        let model = try AppleDocument(components: [score])
        let view = AnswerView()
        model.onChange = { [weak model] in if let model { view.display(model) } }
        model.push("$n = 10\nroot = Score($n)")
        model.finish()
        #expect(model.errors.isEmpty)
        let field = try #require(view.stack.arrangedSubviews.first as? NSTextField)
        #expect(field.stringValue == "10 pts")
        model.edit("$n", .number(42))
        #expect(view.stack.arrangedSubviews.first === field)
        #expect(field.stringValue == "42 pts")
        #expect(try model.pdf().string?.contains("42 points") == true)
        #expect(model.prompt.contains("Score(points)"))
        #expect(model.specJSON.contains("Score(points: any)"))
        model.reset()
        model.push(#"root = Score("invalid")"#)
        model.finish()
        #expect(!model.errors.isEmpty && model.nodes.isEmpty)
        #expect(throws: (any Error).self) { try AppleDocument(components: [score, score]) }
    }

    @Test func explicitHostEvents() throws {
        var events: [HostAction] = []
        let model = try AppleDocument(components: []) { events.append($0) }
        model.push(#"root = Card([Button("Open", @OpenUrl("https://example.com")), Button("Ask", @ToAssistant("Next"))])"#)
        #expect(!model.hostReady)
        model.finish()
        #expect(model.errors.isEmpty && events.isEmpty)
        for block in model.blocks { model.perform(try #require(block.action)) }
        #expect(events.map(\.request) == [.openURL(URL(string:"https://example.com")!), .continueConversation(message:"Next",contextJSON:nil)])
        for bad in ["file:///tmp/secret", "https://admin@example.com", "javascript:alert(1)"] {
            model.reset()
            model.push("root = Button(\"Open\", @OpenUrl(\"\(bad)\"))")
            model.finish()
            #expect(model.blocks.first?.action == nil && !model.errors.isEmpty)
        }
        #expect(events.count == 2)
    }

    @Test func defaultDeniesExternalActions() throws {
        let model = try AppleDocument()
        model.push(#"root = Button("Send", @ToAssistant("Hi"))"#)
        model.finish()
        #expect(model.blocks.first?.action == nil && model.errors.count == 1)
    }
}

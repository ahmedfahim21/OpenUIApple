import Testing
@testable import OpenUIApple

@MainActor struct ProtocolTests {
    @Test func entrySeverity() throws {
        for (source, warning) in [("title = Text(\"Hello\")", false), ("page = Card([Text(\"Hello\")])", true), ("root = 5", false)] {
            let doc = try AppleDocument()
            doc.push(source)
            #expect(!doc.issues.contains { $0.code == "no-root" })
            doc.finish()
            #expect(doc.issues.filter { $0.code == "no-root" }.map(\.severity) == [warning ? .warning : .error])
            #expect(doc.errors.isEmpty == warning)
            #expect(doc.nodes.isEmpty != warning)
        }
    }

    @Test func retriesAndBoundaries() throws {
        let prefix = "stale\n]]>openui:context\n{}\n]]>openui:end\ncut off"
        let message = StoredAnswer(reading: prefix + "]]>openui:content?library=My+App%401.0\r\nok\r\n]]>openui:future\nignore\n]]>openui:context\n{}\n]]>openui:end")
        #expect(message == (try StoredAnswer(content: "ok", library: "My App@1.0", context: "{}", finished: true)))
        #expect(StoredAnswer(reading: "ok\n]]>open", streaming: true).content == "ok")
        #expect(StoredAnswer(reading: "ok]]>openui:con", streaming: true).content == "ok")
        #expect(StoredAnswer(reading: "ok\n]]>openui:end\nmore").content == "ok\nmore")
        #expect(throws: StoredAnswer.Failure.embeddedMarker) { try StoredAnswer(content: "a\n]]>openui:end", finished: true) }
    }

    @Test func approvedStateOnly() throws {
        let doc = try AppleDocument()
        doc.push("$note = \"default\"\n$private = \"\"\nroot = Card([Input(\"Note\", $note)])")
        doc.finish()
        doc.edit("$note", .string("rush"))
        doc.edit("$private", .string("secret"))
        let saved = try doc.storedMessage(fields: ["$note"], library: "Test@1")
        #expect(!saved.encoded.contains("secret"))
        #expect(saved.context == #"{"formState":{"$note":"rush"}}"#)
        try doc.restore(StoredAnswer(reading: saved.encoded))
        #expect(doc.state == ["$note": "\"rush\"", "$private": "\"\""])
        #expect(doc.errors.isEmpty && doc.nodes.count == 1)
        let invalid = try StoredAnswer(content: "", context: #"{"formState":false}"#, finished: true)
        #expect(throws: StoredAnswer.Failure.invalidState) { try doc.restore(invalid) }
        #expect(doc.state["$note"] == "\"rush\"")
    }
}

import AppKit
import PDFKit
import Testing
@testable import OpenUIApple

@MainActor
@Suite(.serialized)
struct AnswerPanelTests {
    private func program(_ title: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let guide = try String(contentsOf: root.appendingPathComponent("Sources/OpenUIApple/OpenUIApple.docc/Examples.md"), encoding: .utf8)
        let section = try #require(guide.components(separatedBy: "### " + title + "\n").dropFirst().first)
        return try #require(section.components(separatedBy: "```").dropFirst().first)
    }

    private func views<T: NSView>(_ type: T.Type, in root: NSView) -> [T] {
        if let match = root as? T { return [match] }
        return root.subviews.flatMap { views(type, in: $0) }
    }

    private func mount() throws -> (AppleDocument, AnswerView, NSWindow) {
        _ = NSApplication.shared
        let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copy")
        let doc = try AppleDocument(components: [], tools: [], actions: [copy]) { _ in
            Testing.Issue.record("Selecting an option must not trigger a host action")
        }
        let view = AnswerView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 800),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = view
        doc.onChange = { [weak doc, weak view] in if let doc { view?.display(doc) } }
        return (doc, view, window)
    }

    @Test func choicesUpdateOnlyTheirBindings() throws {
        let (doc, view, window) = try mount()
        defer { window.contentView = nil }
        let cases = [
            ("Exhibit cover", "m16", "$photo", "m16"),
            ("Show rundown", "19:00", "$cue", "19:00"),
            ("Return options", "Post", "$method", "Post"),
            ("Venue terms", "Sample venue agreement  ·  Page 3 · §4", "$show", "false"),
            ("Study sprint", "Trees", "$topic", "Trees"),
            ("Train shortlist", "#2  Local", "$train", "Local"),
            ("Festival planner", "2027-05-15", "$day", "2027-05-15"),
            ("Release checklist", "Docs", "$task", "Web/Docs")
        ]
        for (example, button, key, value) in cases {
            doc.reset()
            for line in try program(example).split(separator: "\n") { doc.push(line + "\n") }
            doc.finish()
            #expect(doc.errors.isEmpty, "\(example): \(doc.errors)")
            let panel = try #require(views(AnswerPanelView.self, in: view).first)
            let original = doc.state
            let pick = try #require(views(NSButton.self, in: panel).first { $0.title == button })
            pick.performClick(nil)
            #expect(doc.state[key] == (key == "$show" ? value : "\"" + value + "\""))
            #expect(doc.state.filter { $0.key != key } == original.filter { $0.key != key })
            #expect(doc.errors.isEmpty)
            #expect(views(AnswerPanelView.self, in: view).first === panel)
            let pdf = try doc.pdf()
            if key == "$show" { #expect(pdf.string?.contains("Cancellations") == true) }
            if key == "$photo" {
                #expect(views(NSTextField.self, in: panel).contains { $0.stringValue.contains("Image unavailable") })
                let image = try #require(NSImage(systemSymbolName: "photo", accessibilityDescription: nil))
                view.galleryImages = ["m16": image]
                #expect(views(NSImageView.self, in: panel).contains { $0.image === image })
            }
            if key == "$method" {
                let collapse = try #require(views(NSButton.self, in: panel).first { $0.title == "Post" })
                collapse.performClick(nil)
                #expect(doc.state[key] == "\"\"")
            }
            if key == "$task" {
                let folder = try #require(views(NSButton.self, in: panel).first { $0.title == "Mac" })
                folder.performClick(nil)
                #expect(!views(NSButton.self, in: panel).contains { $0.title == "Archive" })
                #expect(doc.state[key] == "\"Web/Docs\"")
            }
        }
    }

    @Test func tabSwitchAndRerankingPreserveUnrelatedSelections() throws {
        let (doc, view, window) = try mount()
        defer { window.contentView = nil }
        doc.push(try program("Rain plan"))
        doc.finish()
        doc.edit("$people", .number(13))
        let tabs = try #require(views(NSSegmentedControl.self, in: view).first)
        tabs.selectedSegment = 0
        #expect(tabs.sendAction(tabs.action, to: tabs.target))
        #expect(doc.state == ["$people":"13", "$weather":"\"Sun\""])
        #expect(doc.blocks.first { $0.label == "Total" }?.value.text == "$222")
        doc.reset()
        doc.push(try program("Train shortlist"))
        doc.finish()
        doc.edit("$weight", .number(0))
        let ranked = try #require(doc.blocks.first { $0.type == "RankedList" })
        #expect(AnswerPanel(ranked)?.rows.map { $0[0] } == ["Local", "Regional", "Express"])
        #expect(doc.state["$train"] == "\"Regional\"")
    }

    @Test func rejectsInvalidChoicesBeforeIndexingRows() throws {
        let (doc, view, window) = try mount()
        defer { window.contentView = nil }
        for source in [
            #"ImageGallery("Pick", [["photo"]], "photo")"#,
            #"Comparison("Plans", ["A","B"], [["Price","1"]], "A")"#,
            #"Timeline("Day", [["9","Talk","Room A"],["9","Lunch","Room B"]], "9")"#,
            #"Accordion("FAQ", [["Q","A"]], "other")"#,
            #"Tabs("Modes", [["A","a"],["A","b"]], "A")"#,
            #"Citation("Source", "p1", "", true)"#,
            #"SuggestionChips("Scope", ["a","a"], "a")"#,
            #"RankedList("Places", [["X","wrong","nearby"]], "X")"#,
            #"Calendar("Meet", [["2027-02-29","Call"]], "2027-02-28")"#,
            #"TreeView("Tasks", [["a","A"],["a/b","B"]], "a")"#
        ] {
            doc.reset()
            doc.push("root = " + source)
            doc.finish()
            #expect(!doc.errors.isEmpty, "\(source)")
            #expect(views(AnswerPanelView.self, in: view).count == 1)
        }
    }

    @Test func typingSurvivesEveryChunkAndSupplierPatch() throws {
        let (doc, view, window) = try mount()
        let parts = try program("Print break-even").components(separatedBy: "\n$shop =")
        try #require(parts.count == 2)
        doc.push(parts[0] + "\n")
        let input = try #require(views(NSTextField.self, in: view).first { $0.isEditable })
        #expect(window.makeFirstResponder(input))
        let editor = try #require(input.currentEditor() as? NSTextView)
        editor.insertText("1", replacementRange: NSRange(location: 0, length: 2))
        let key = try #require(view.inspectionKey(for: input))
        let detail = try #require(view.inspect(key, reveal: true))
        #expect(detail.component == "Input")
        #expect(detail.statement == "qty")
        #expect(detail.nativeClass == "NSTextField")
        #expect(detail.field == "$qty")
        #expect(detail.properties.contains("label = \"Posters\""))
        #expect(detail.validation == nil)
        #expect(!detail.partial)
        #expect(view.inspectionKey(for: view) == nil)
        let tail = Array("$shop =" + parts[1])
        func check(_ value: String, caret: Int) {
            #expect(view.inspect(key)?.value == doc.state["$qty"])
            #expect(view.inspectableRows.first?.key == key)
            #expect(window.firstResponder === editor)
            #expect(input.currentEditor() === editor)
            #expect(editor.selectedRange() == NSRange(location: caret, length: 0))
            #expect(editor.string == value)
            #expect(doc.state["$qty"] == "\"" + value + "\"")
        }
        for i in stride(from: 0, to: tail.count, by: 13) {
            if i == 65 { editor.insertText("8", replacementRange: editor.selectedRange()) }
            doc.push(String(tail[i..<min(i + 13, tail.count)]))
            check(i < 65 ? "1" : "18", caret: i < 65 ? 1 : 2)
        }
        doc.finish()
        #expect(doc.errors.isEmpty)
        #expect(doc.blocks.first { $0.label == "Selected quote" }?.value.text == "$78")
        editor.setSelectedRange(NSRange(location: 1, length: 0))
        doc.applyPatch("setup = 45")
        check("18", caret: 1)
        #expect(doc.errors.isEmpty)
        #expect(doc.blocks.first { $0.label == "Selected quote" }?.value.text == "$63")
        let pick = try #require(views(NSSegmentedControl.self, in: view).first)
        pick.selectedSegment = 0
        #expect(pick.sendAction(pick.action, to: pick.target))
        #expect(doc.blocks.first { $0.label == "Selected quote" }?.value.text == "$72")
        doc.reset()
        #expect(view.inspect(key) == nil)
        #expect(view.inspectionKey(for: input) == nil)
    }

    @Test func pdfChangesUpdateTheMountedRowAndTotal() throws {
        let (doc, view, window) = try mount()
        defer { window.contentView = nil }
        doc.push(try program("Catering order"))
        doc.finish()
        let original = doc.state
        let total = try #require(views(NSTextField.self, in: view).first { $0.stringValue == "$416" })
        let form = try doc.makeForm()
        let field = try #require(form.pdf.page(at: 0)?.annotations.first { $0.widgetStringValue == "28" })
        field.widgetStringValue = "31"
        try form.apply()
        #expect(doc.state == original.merging(["$standard": "31"]) { _, new in new })
        #expect(try doc.tableRows(at: 0).first == ["Standard", "31", "12", "372"])
        #expect(total.stringValue == "$452")
        #expect(total.layer?.animation(forKey: "pdfValueChanged") != nil)
        #expect(try doc.makeForm().pdf.string?.contains("$452") == true)
    }
}

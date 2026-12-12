import AppKit
import PDFKit
import Testing
@testable import OpenUIApple

@MainActor
@Suite(.serialized)
struct RendererTests {
    @Test func progressiveInputAndState() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        let view = AnswerView()
        doc.onChange = { view.display(doc) }
        doc.push("""
        $ready = false
        $name = "Mae"
        root = Card([flag, label, button])
        flag = Checkbox("Ready", $ready)

        """)
        let control = try #require(view.stack.arrangedSubviews.first)
        let check = try #require(control.subviews.compactMap { $0 as? NSButton }.first)
        #expect(doc.state == ["$ready":"false", "$name":"\"Mae\""])
        check.performClick(nil)
        #expect(doc.state == ["$ready":"true", "$name":"\"Mae\""])
        doc.push("label = Text($ready ? \"Ready 🎒\" : \"Waiting\")\n")
        doc.push("button = Button(\"Restore\", @Reset($ready))")
        doc.finish()
        #expect(doc.errors.isEmpty)
        #expect(view.stack.arrangedSubviews.first === control)
        #expect(doc.blocks.map(\.type) == ["Checkbox", "Text", "Button"])
        #expect(doc.blocks[1].lines == ["Ready 🎒"])
        doc.perform(try #require(doc.blocks.last?.action))
        #expect(doc.state == ["$ready":"false", "$name":"\"Mae\""])
        #expect(doc.blocks[1].lines == ["Waiting"])
        doc.reset()
        #expect(doc.nodes.isEmpty && doc.state.isEmpty && view.stack.arrangedSubviews.isEmpty)
    }

    @Test func streamedAndBatchAgree() throws {
        let source = """
        $n = 1
        root = Card([Heading("東京"), Progress($n), Button("Add", @Set($n, $n + 1))])
        """
        let doc = try AppleDocument()
        for c in source { doc.push(String(c)) }
        doc.finish()
        let batch = try AppleDocument()
        batch.push(source)
        batch.finish()
        #expect(doc.errors.isEmpty)
        #expect(doc.nodes == batch.nodes)
        #expect(doc.blocks.map(\.lines) == batch.blocks.map(\.lines))
        doc.perform(try #require(doc.blocks.last?.action))
        #expect(doc.state == ["$n":"2"])
        #expect(doc.blocks[1].lines == ["2%"])
    }

    @Test func diagnosticsAndPins() throws {
        let doc = try AppleDocument()
        doc.push("root = Card([Map([[\"Kyoto\",35,135],[\"Bad\",100,2]]), Progress(105)])")
        doc.finish()
        #expect(doc.hasMap)
        let pin = try #require(doc.blocks.first?.pins.first)
        #expect(pin.name == "Kyoto" && pin.latitude == 35 && pin.longitude == 135)
        #expect(doc.blocks.first?.pins.count == 1)
        #expect(doc.errors.count == 2)
        doc.reset()
        doc.push("root = MissingControl(\"unsupported\")")
        doc.finish()
        #expect(!doc.errors.isEmpty)
        doc.reset()
        doc.push("root = Card([missing])")
        doc.finish()
        #expect(!doc.errors.isEmpty)
    }

    @Test func invalidFields() throws {
        let doc = try AppleDocument()
        doc.push(#"root = Form([Checkbox("Flag", "yes"), Input("Name", 2), Select("Day", ["Tue"], "Fri")])"#)
        doc.finish()
        #expect(doc.errors == ["Checkbox needs a Boolean value.", "Input needs a string value.", "Select needs unique options and a matching value."])
    }

    @Test func roundTrip() throws {
        let doc = try AppleDocument()
        let rows = (0..<90).map { "Checkbox(\"Task \($0)\", false)" }.joined(separator: ",")
        doc.push("""
        $person = "June"
        root = Form([Heading("Review"), Input("Name", $person), Checkbox("Done", true), Select("Day", ["Thu","Fri"], "Fri"), \(rows), Heading("Finish")])
        """)
        doc.finish()
        #expect(doc.errors.isEmpty)
        doc.edit("$person", .string("Kai"))
        let data = try #require(try doc.pdf().dataRepresentation())
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.pageCount > 1)
        let outline = try #require(pdf.outlineRoot)
        #expect(outline.numberOfChildren == 2)
        #expect(outline.child(at: 0)?.destination?.page === pdf.page(at: 0))
        #expect(outline.child(at: 1)?.label == "Finish")
        #expect(outline.child(at: 1)?.destination?.page === pdf.page(at: pdf.pageCount - 1))
        let fields = (0..<pdf.pageCount).compactMap { pdf.page(at: $0) }.flatMap(\.annotations)
        try #require(fields.count == 93)
        #expect(Set(fields.compactMap(\.fieldName)).count == fields.count)
        #expect(fields[0].widgetStringValue == "Kai")
        #expect(fields[1].buttonWidgetState == .onState)
        #expect(fields[2].widgetStringValue == "Fri")
        #expect(fields.dropFirst(3).allSatisfy { $0.buttonWidgetState == .offState })
        #expect(pdf.string?.contains("Task 89") == true)
    }
}

extension RendererTests {
    @Test func applyPDFEditsTogether() throws {
        let doc = try AppleDocument()
        doc.push("""
        $name = "Kai"
        $day = "Friday"
        $guest = false
        $other = 42
        root = Form([Input("Name", $name, {required: true}), Select("Day", ["Friday", "Saturday"], $day), Checkbox("Guest", $guest), Text($name + " " + $day)])
        """)
        doc.finish()
        let before = doc.state
        let form = try doc.makeForm()
        let fields = try #require(form.pdf.page(at: 0)).annotations
        try #require(form.fieldCount == 3 && fields.count == 3)
        var changes = 0
        doc.onChange = { changes += 1 }
        fields[0].widgetStringValue = ""
        fields[1].widgetStringValue = "Saturday"
        fields[2].buttonWidgetState = .onState
        #expect(throws: FormIssue.self) { try form.apply() }
        #expect(doc.state == before && changes == 0)
        fields[0].widgetStringValue = "Mira"
        try form.apply()
        #expect(changes == 1 && doc.errors.isEmpty)
        #expect(doc.state == ["$name":"\"Mira\"", "$day":"\"Saturday\"", "$guest":"true", "$other":"42"])
        #expect(doc.blocks.last?.lines == ["Mira Saturday"])
        #expect(throws: FormIssue.self) { try form.apply() }
        #expect(changes == 1)
    }
}

extension RendererTests {
    @Test func pdfNumericFieldsRecalculateTogether() throws {
        let doc = try AppleDocument()
        doc.push("""
        $hours = 12
        $rate = 95
        $paid = false
        root = Form([Stepper("Hours", 1, 40, $hours), Slider("Rate", 60, 160, $rate), Toggle("Paid", $paid), Text("$" + $hours * $rate)])
        """)
        doc.finish()
        let before = doc.state
        let form = try doc.makeForm()
        let fields = try #require(form.pdf.page(at: 0)).annotations
        try #require(form.fieldCount == 3 && fields.count == 3)
        #expect(fields[0].widgetStringValue == "12")
        #expect(fields[1].widgetStringValue == "95")
        fields[1].widgetStringValue = "100.5"
        for bad in ["", "NaN", "inf", "0", "41", "1.5"] {
            fields[0].widgetStringValue = bad
            #expect(throws: FormIssue.self) { try form.apply() }
            #expect(doc.state == before)
        }
        fields[0].widgetStringValue = "16"
        try form.apply()
        #expect(doc.state == ["$hours": "16", "$rate": "100.5", "$paid": "false"])
        #expect(doc.blocks.last?.lines == ["$1608"])
        let updated = try doc.makeForm()
        #expect(updated.pdf.page(at: 0)?.annotations.first?.widgetStringValue == "16")
    }
}

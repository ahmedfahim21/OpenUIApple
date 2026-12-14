import AppKit
import MapKit
import PDFKit
import Testing
@testable import OpenUIApple

@MainActor
@Suite(.serialized)
struct InteractionTests {
    private func load(_ source: String) throws -> AppleDocument {
        _ = NSApplication.shared
        let model = try AppleDocument()
        model.push(source)
        model.finish()
        return model
    }

    private func control<T: NSView>(_ type: T.Type, in root: NSView) -> T? {
        if let match = root as? T { return match }
        for child in root.subviews {
            if let result = control(type, in: child) { return result }
        }
        return nil
    }

    @Test func nativeBindings() throws {
        let doc = try load("""
        $n = 3
        $day = "Sat"
        $enabled = true
        root = Card([Row([Column([Slider("Goal", 0, 10, $n), Stepper("Goal", 0, 10, $n)]), Toggle("On", $enabled)]), Segmented("Day", ["Sat", "Sun"], $day), Metric("Total", $n * 2)])
        """)
        #expect(doc.errors.isEmpty)
        let view = AnswerView()
        doc.onChange = { [weak doc] in if let doc { view.display(doc) } }
        view.display(doc)
        let slider = try #require(control(NSSlider.self, in: view))
        let stepper = try #require(control(NSStepper.self, in: view))
        let toggle = try #require(control(NSSwitch.self, in: view))
        let segments = try #require(control(NSSegmentedControl.self, in: view))
        #expect(slider.doubleValue == 3 && toggle.state == .on && segments.selectedSegment == 0)
        slider.doubleValue = 7
        slider.sendAction(slider.action, to: slider.target)
        #expect(stepper.doubleValue == 7)
        #expect(doc.state == ["$n":"7", "$day":"\"Sat\"", "$enabled":"true"])
        #expect(doc.blocks.last?.value.number == 14)
        stepper.doubleValue = 9
        stepper.sendAction(stepper.action, to: stepper.target)
        #expect(slider.doubleValue == 9)
        segments.selectedSegment = 1
        segments.sendAction(segments.action, to: segments.target)
        toggle.state = .off
        toggle.sendAction(toggle.action, to: toggle.target)
        #expect(doc.state == ["$n":"9", "$day":"\"Sun\"", "$enabled":"false"])
        #expect(control(NSSlider.self, in: view) === slider)
    }

    @Test func narrowGridShowsEntireLastRowWithLegacyScrollers() throws {
        let doc = try load(#"root = Table(["Flat","Rent","Metro","Rating"], [["A",32000,6,4],["B",35000,18,3],["C",28000,9,5]])"#)
        let view = AnswerView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 539, height: 430),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = view
        view.display(doc)
        let grid = try #require(control(Grid.self, in: view))
        grid.scrollerStyle = .legacy
        grid.table.columnAutoresizingStyle = .noColumnAutoresizing
        for column in grid.table.tableColumns { column.minWidth = 150; column.width = 150 }
        grid.table.sizeLastColumnToFit()
        for _ in 0..<3 { view.layoutSubtreeIfNeeded() }
        let last = grid.table.rect(ofRow: 2)
        try #require(last.height > 0)
        #expect(grid.table.bounds.width > grid.contentSize.width)
        #expect(grid.documentVisibleRect.maxY >= last.maxY)
        let legacy = try #require(grid.fittedHeight).constant
        #expect(legacy <= 320)
        grid.scrollerStyle = .overlay
        for _ in 0..<3 { view.layoutSubtreeIfNeeded() }
        #expect(grid.documentVisibleRect.maxY >= last.maxY)
        #expect(try #require(grid.fittedHeight).constant < legacy)
    }

    @Test func virtualTableFiltersBeyondViewportAndReusesCells() throws {
        let doc = try load(#"root = Table(["ID","Batch"], @Each(@Range(0,2000), "n", [n, "Lot " + n]))"#)
        try #require(doc.errors.isEmpty, "\(doc.errors)")
        let view = AnswerView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 450),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = view
        view.display(doc)
        view.layoutSubtreeIfNeeded()
        let grid = try #require(control(Grid.self, in: view))
        #expect(grid.table.numberOfRows == 2000)
        #expect(grid.table.view(atColumn: 0, row: 1999, makeIfNecessary: false) == nil)
        grid.table.scrollRowToVisible(1999)
        let last = try #require(grid.table.view(atColumn: 1, row: 1999, makeIfNecessary: true) as? NSTableCellView)
        #expect(last.textField?.stringValue == "Lot 1999")
        grid.search.stringValue = "Lot 1999"
        grid.refresh()
        #expect(grid.data == [["1999", "Lot 1999"]])
        grid.search.stringValue = ""
        grid.table.sortDescriptors = [NSSortDescriptor(key: "0", ascending: false)]
        #expect(grid.data.first == ["1999", "Lot 1999"])
        #expect(doc.blocks.first?["rows"].array.first?.array.first == .number(0))
    }

    @Test func sortAndSearch() throws {
        let doc = try load(#"root = Table(["Name","Price"], [["Blue",20],["Red",4],["Bluebell",3]])"#)
        let view = AnswerView()
        view.display(doc)
        let grid = try #require(control(Grid.self, in: view))
        grid.table.sortDescriptors = [NSSortDescriptor(key: "1", ascending: true)]
        #expect(grid.data == [["Bluebell","3"],["Red","4"],["Blue","20"]])
        grid.search.stringValue = "BLUE"
        grid.refresh()
        #expect(grid.data == [["Bluebell","3"],["Blue","20"]])
        #expect(doc.blocks[0].lines == ["Name   |   Price","Blue   |   20","Red   |   4","Bluebell   |   3"])
    }

    @Test func routesAndBookmarks() throws {
        let doc = try load(#"root = Card([Heading("Stops"), Route([["A",15,30],["B",16,31]]), Heading("End")])"#)
        let map = AnswerMap()
        map.display(doc)
        map.display(doc)
        #expect(map.annotations.count == 2)
        #expect(map.overlays.count == 1)
        #expect((map.overlays.first as? MKPolyline)?.pointCount == 2)
        let data = try #require(try doc.pdf().dataRepresentation())
        let pdf = try #require(PDFDocument(data: data))
        #expect(pdf.outlineRoot?.numberOfChildren == 2)
        #expect(pdf.outlineRoot?.child(at: 0)?.label == "Stops")
        #expect(pdf.outlineRoot?.child(at: 1)?.label == "End")
        doc.reset()
        map.display(doc)
        #expect(map.overlays.isEmpty && map.annotations.isEmpty)
    }

    @Test func validationAndBoundaries() throws {
        let doc = try load("""
        $name = ""
        root = Input("Name", $name, {required: true, minLength: 3})
        """)
        #expect(doc.errors.count == 1)
        doc.edit("$name", .string("A"))
        #expect(doc.errors.count == 1)
        doc.edit("$name", .string("Ana"))
        #expect(doc.errors.isEmpty)
        let invalid = try load(#"root = Card([Gauge("G", -1), Sparkline("S", [5]), Slider("X", 2, 1, 1), Route([["Only", 1, 1]])])"#)
        #expect(invalid.errors.count == 4)
        // A Route with no stops yet is waiting for directions, not broken.
        #expect(try load("root = Route([])").errors.isEmpty)
        let huge = try load("root = Card([" + Array(repeating: "Text(\"x\")", count: 513).joined(separator: ",") + "])")
        #expect(huge.blocks.count == 512 && !huge.errors.isEmpty)
    }

    @Test func transportFailurePreservesPartialRender() async throws {
        enum Failure: Error { case offline }
        let doc = try AppleDocument()
        let stream = AsyncThrowingStream<String, Error> { sink in
            sink.yield("root = Text(\"First\")\n")
            sink.finish(throwing: Failure.offline)
        }
        do { try await doc.consume(stream); Issue.record("Expected transport failure") }
        catch Failure.offline { #expect(doc.blocks.first?.lines == ["First"]) }
    }

    @Test func everySplitPoint() throws {
        let source = #"""
        $x = 45
        root = Row([Gauge("Café 🧭", $x), Column([Heading("旅"), Text("a\"b"), Sparkline("daily", [1,2,3])])])
        """#
        let doc = try AppleDocument()
        let batch = try load(source)
        #expect(batch.errors.isEmpty)
        for i in 0...source.count {
            doc.reset()
            doc.push(String(source.prefix(i)))
            doc.push(String(source.dropFirst(i)))
            doc.finish()
            #expect(doc.nodes == batch.nodes && doc.state == batch.state)
            #expect(doc.blocks.map(\.lines) == batch.blocks.map(\.lines))
            #expect(doc.errors.isEmpty)
        }
    }
}

extension InteractionTests {
    @Test func commonStackStreamsAndKeepsControls() throws {
        let doc = try AppleDocument()
        let view = AnswerView()
        doc.onChange = { view.display(doc) }
        defer { doc.onChange = nil }
        doc.push("$n = 1\nroot = Stack([body, actions], \"column\", \"s\")\n")
        doc.push("body = TextContent(\"Hello\", \"large\")\n")
        let label = try #require(control(NSTextField.self, in: view))
        #expect(label.stringValue == "Hello" && label.font?.pointSize == 18)
        doc.push("actions = Buttons([Button(\"Add\", @Set($n, $n + 1))], \"row\")")
        doc.finish()
        #expect(doc.errors.isEmpty)
        #expect(control(NSTextField.self, in: view) === label)
        let group = try #require(view.stack.arrangedSubviews.first as? NSStackView)
        #expect(group.orientation == .vertical && group.spacing == 8)
        let buttons = try #require(group.arrangedSubviews.last as? NSStackView)
        #expect(buttons.orientation == .horizontal)
        let add = try #require(control(NSButton.self, in: buttons))
        add.performClick(nil)
        #expect(doc.state == ["$n":"2"])
        let invalid = try load(#"root = Stack([Buttons([Text("Oops")])], "diagonal", "huge")"#)
        #expect(invalid.errors.count == 3)
    }
}

extension InteractionTests {
    @Test func centeredTableLabelsAndInlineStepper() throws {
        let doc = try load("""
        $copies = 4
        root = Column([Stepper("Copies", 1, 20, $copies), Table(["Category","Budget","Spent"], [["Rent",920,920],["Food",400,380],["Transit",150,125]])])
        """)
        let view = AnswerView()
        view.display(doc)
        let grid = try #require(control(Grid.self, in: view))
        let stepper = try #require(control(NSStepper.self, in: view))
        let pair = try #require(stepper.superview as? NSStackView)
        let value = try #require(pair.arrangedSubviews.first as? NSTextField)
        #expect(value.stringValue == "4")
        for width in [480.0, 900.0] {
            view.frame = NSRect(x: 0, y: 0, width: width, height: 500)
            view.layoutSubtreeIfNeeded()
            #expect(abs(value.frame.midY - stepper.frame.midY) <= 1)
            #expect((4...14).contains(stepper.frame.minX - value.frame.maxX))
            for row in 0..<3 {
                for column in 0..<3 {
                    let cell = try #require(grid.table.view(atColumn: column, row: row, makeIfNecessary: true) as? NSTableCellView)
                    cell.layoutSubtreeIfNeeded()
                    let label = try #require(cell.textField)
                    let rect = cell.convert(label.frame, to: grid.table)
                    #expect(abs(rect.midY - grid.table.rect(ofRow: row).midY) <= 1)
                    #expect(label.stringValue == grid.data[row][column])
                }
            }
        }
        stepper.integerValue = 5
        stepper.sendAction(stepper.action, to: stepper.target)
        view.display(doc)
        #expect(doc.state == ["$copies":"5"] && value.stringValue == "5")
    }
}

extension InteractionTests {
    @Test func groupedFormRowsStayUniqueWhileStreaming() throws {
        let doc = try AppleDocument()
        let view = AnswerView()
        doc.onChange = { view.display(doc) }
        defer { doc.onChange = nil }
        let source = """
        $due = "2026-12-20"
        $paid = false
        root = Column([Form([client, due, paid, send])])
        client = Input("Client", "Northwind")
        due = DatePicker("Due", $due)
        paid = Checkbox("Paid", $paid)
        send = Button("Mark paid", @Set($paid, true))
        """
        for character in source { doc.push(String(character)) }
        doc.finish()
        #expect(doc.errors.isEmpty)
        let form = try #require(view.stack.arrangedSubviews.first as? NSStackView)
        #expect(form.arrangedSubviews.count == 4)
        #expect(Set(form.arrangedSubviews.compactMap { $0.identifier?.rawValue }).count == 4)
        let row = try #require(form.arrangedSubviews.first as? NSStackView)
        #expect(row.orientation == .horizontal)
        let picker = try #require(control(NSDatePicker.self, in: view))
        picker.dateValue = try #require(CalendarDay.date("2027-01-05"))
        picker.sendAction(picker.action, to: picker.target)
        #expect(try doc.value("$due", as: String.self) == "2027-01-05")
        let invalid = try load(#"root = DatePicker("Due", "20/12/2026")"#)
        #expect(invalid.errors == ["DatePicker needs a YYYY-MM-DD value."])
        #expect(CalendarDay.date("2026-02-30") == nil)
    }

    @Test func pdfTablesAlignAmountsAndCarryTheTitle() throws {
        let doc = try load("""
        root = Card([Heading("Invoice INV-204"), Table(["Item", "Hours", "Amount"], [["Design review", "6", "$720.00"], ["Prototype", "10", "$1,200.00"]]), Metric("Total", "$1,920.00")])
        """)
        let pdf = try doc.pdf()
        #expect(pdf.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "Invoice INV-204")
        let text = try #require(pdf.string)
        for piece in ["Design review", "$1,200.00", "Total", "$1,920.00", "Amount"] { #expect(text.contains(piece)) }
        let page = try #require(pdf.page(at: 0))
        let amountRange = try #require(text.range(of: "$720.00"))
        let headerRange = try #require(text.range(of: "Amount"))
        let amount = try #require(page.selection(for: NSRange(amountRange, in: text)))
        let header = try #require(page.selection(for: NSRange(headerRange, in: text)))
        #expect(abs(amount.bounds(for: page).maxX - header.bounds(for: page).maxX) < 2)
    }
}

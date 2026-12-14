import SwiftUI
import WidgetKit
import OpenUIAppleWidgets
import AppKit
import MapKit
import PDFKit
import OpenUIApple

extension Studio {
    /// Waits for queries such as Apple Maps directions, and fails loudly if one did not succeed.
    func settle(_ title: String) async throws {
        for _ in 0..<2000 where !document.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        precondition(document.pendingTools.isEmpty, "Timed out loading \(title)")
        precondition(document.toolFailures.isEmpty, "\(title): \(document.toolFailures)")
    }

    /// Generate documentation from the same programs that ship in the playground.
    func generateExamples() async throws {
        // Device names are user-editable. Filter by hardware type and runtime instead.
        let inventory = Data(#"""
        {"devices":{
          "com.apple.CoreSimulator.SimRuntime.iOS-26-0":[
            {"name":"Desk","udid":"00000000-0000-0000-0000-000000000001","deviceTypeIdentifier":"SimDeviceType.iPhone-17","state":"Booted"},
            {"name":"Tablet","udid":"00000000-0000-0000-0000-000000000002","deviceTypeIdentifier":"SimDeviceType.iPad-Air","state":"Shutdown"}],
          "com.apple.CoreSimulator.SimRuntime.watchOS-10-0":[
            {"name":"Wrist","udid":"00000000-0000-0000-0000-000000000003","deviceTypeIdentifier":"SimDeviceType.Apple-Watch-SE","state":"Shutdown"}],
          "com.apple.CoreSimulator.SimRuntime.iOS-16-4":[
            {"name":"Old","udid":"00000000-0000-0000-0000-000000000004","deviceTypeIdentifier":"SimDeviceType.iPhone-14","state":"Shutdown"}]}}
        """#.utf8)
        let widgets = try Simulator.available(inventory, activity: false)
        let activities = try Simulator.available(inventory, activity: true)
        precondition(widgets.map(\.name) == ["Desk", "Tablet", "Wrist"])
        precondition(activities == [widgets[0]] && activities[0].version == "26.0" && activities[0].booted)
        let folder = URL(fileURLWithPath: ".build/gallery", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try checkWidgetExamples(in: folder)
        window.appearance = NSAppearance(named: .aqua)
        answer.drawsBackground = true
        answer.backgroundColor = .windowBackgroundColor
        window.setContentSize(NSSize(width: 930, height: 680))
        window.contentView?.layoutSubtreeIfNeeded()
        precondition(answer.bounds.width > 450)
        window.setContentSize(NSSize(width: 1150, height: 776))
        editor.string = "root = Text(\"Kept\")"
        textDidChange(Notification(name: NSText.didChangeNotification))
        sampleList.selectRowIndexes([1], byExtendingSelection: false)
        sampleList.selectRowIndexes([0], byExtendingSelection: false)
        precondition(editor.string == "root = Text(\"Kept\")")
        restoreSample()
        play()
        precondition(!document.nodes.isEmpty && !editor.isEditable)
        play()
        precondition(editor.isEditable && document.errors.isEmpty)
        inspectorItem.isCollapsed = false
        window.contentView?.layoutSubtreeIfNeeded()
        precondition(inspectorPane.bounds.width > 250 && answer.bounds.width > 400)
        inspectorItem.isCollapsed = true
        // Exercise the toolbar from a non-map, non-form dashboard.
        targets.selectedSegment = 1
        switchTarget()
        precondition((form?.fieldCount ?? 0) > 0 && !pdf.isHidden)
        sampleList.selectRowIndexes([1], byExtendingSelection: false)
        let checklist = sample
        targets.selectedSegment = 2
        switchTarget()
        try await settle("Walking tour")
        precondition(map.annotations.count == 3 && map.overlays.count == 1)
        precondition((map.overlays.first as? MKPolyline)?.pointCount ?? 0 > 3, "Walking tour should follow a path, not straight lines")
        targets.selectedSegment = 1
        switchTarget()
        precondition(sample == checklist && !pdf.isHidden)
        for (i, example) in Example.all.enumerated() {
            precondition(NSImage(systemSymbolName: example.icon, accessibilityDescription: nil) != nil)
            if destination != example.destination {
                targets.selectedSegment = Destination.allCases.firstIndex(of: example.destination)!
                switchTarget()
            }
            guard let row = visibleSamples.firstIndex(of: i) else { throw CocoaError(.fileReadCorruptFile) }
            sampleList.selectRowIndexes([row], byExtendingSelection: false)
            precondition(sample == i && destination == example.destination)
            precondition(targets.isEnabled(forSegment: 2))
            if example.replayPatch != nil {
                play()
                guard let input = (window.firstResponder as? NSTextView), input.isFieldEditor else {
                    preconditionFailure("Replay must focus the quantity input on the first chunk")
                }
                guard let field = input.delegate as? NSTextField, window.pick?(field) == true else {
                    preconditionFailure("Could not inspect the active quantity field")
                }
                precondition(inspector.string.contains("NSTextField") && inspector.string.contains("$qty"))
                precondition((editor.string as NSString).substring(with: editor.selectedRange()).hasPrefix("qty = Input"))
                input.insertText("1", replacementRange: input.selectedRange())
                tick()
                input.insertText("8", replacementRange: input.selectedRange())
                while timer != nil { tick() }
                precondition(window.firstResponder === input && input.selectedRange() == NSRange(location: 2, length: 0))
                precondition(input.string == "18" && document.state["$qty"] == "\"18\"")
                let quote = try document.widgetEntry(title: "Print", primary: "Selected quote")
                precondition(quote.primary.value == "$63", "The saved supplier edit must use the typed quantity")
                precondition(inspector.string.contains("Value  \"18\"") && inspector.string.contains("setup = 45"))
                window.makeFirstResponder(nil)
                inspectorItem.isCollapsed = true
            }
            if destination == .pdf {
                try await settle(example.title)
                precondition(!pdf.isHidden && visibleSamples.allSatisfy { Example.all[$0].destination == .pdf })
                if example.attachment != nil {
                    // Every quote in the review must be found in the attached document.
                    let marks = (0..<(pdf.document?.pageCount ?? 0)).flatMap { pdf.document?.page(at: $0)?.annotations ?? [] }
                    precondition(form == nil && applyButton.isHidden && issue.textColor != .systemRed, "\(example.title): \(issue.stringValue)")
                    precondition(marks.filter { $0.type == "Text" }.count == document.nodes.filter { $0.hasSuffix("Highlight") }.count)
                } else {
                    precondition(!applyButton.isHidden && (form?.fieldCount ?? 0) > 0)
                }
            } else if destination == .map {
                let overlays = example.source.components(separatedBy: "Route(").count + example.source.components(separatedBy: "Area(").count - 2
                try await settle(example.title)
                precondition(!map.isHidden && map.annotations.count >= 3, "\(example.title): \(map.annotations.count) pins")
                precondition(map.overlays.count == overlays)
                play()
                precondition(destination == .map && !map.isHidden)
                if timer != nil { play() }
                try await settle(example.title)
                precondition(document.hasMap && !map.isHidden && map.annotations.count >= 3)
            }
            document.reset()
            for chunk in example.source.split(separator: "\n") { document.push(chunk + "\n") }
            document.finish()
            try await settle(example.title)
            precondition(document.errors.isEmpty, "\(example.title): \(document.errors)")
            window.contentView?.layoutSubtreeIfNeeded()
            if !pdf.isHidden && !answer.isHidden {
                precondition(pdf.bounds.width >= 390 && answer.bounds.width >= 390, "Missing side-by-side preview")
            } else {
                precondition(answer.bounds.width > 450, "Missing preview width")
            }
            // Audit controls in the mounted view, including examples opened in a second destination.
            func checkLabels(_ view: NSView) {
                if view is NSSlider || view is NSStepper || view is NSSwitch || view is NSDatePicker ||
                   (view as? NSTextField)?.isEditable == true {
                    precondition(view.accessibilityLabel()?.isEmpty == false, "\(example.title): missing label on \(view)")
                }
                if view is NSControl || view is MKMapView { return }
                view.subviews.forEach(checkLabels)
            }
            checkLabels(answer)
            for _ in 0..<1000 where snapshotting { try await Task.sleep(for: .milliseconds(20)) }
            let menu = destinationsMenu()
            menuNeedsUpdate(menu)
            precondition(menu.items.contains { $0.action == #selector(showWidget) } == !document.widgetMetricLabels.isEmpty)
            precondition(menu.items.filter { $0.action == #selector(saveTable(_:)) }.count == document.tableHeaders.count)
            if example.title == "Studio metrics" {
                let entry = try document.widgetEntry(title: "Listening room", primary: "Listeners", secondary: "Downloads")
                try JSONEncoder().encode(entry).write(to: folder.appendingPathComponent("Widget.json"), options: .atomic)
                let view = AnswerWidgetView(entry, family: .systemMedium)
                    .padding(18).frame(width: 332, height: 150)
                    .foregroundStyle(.white).tint(.white)
                    .background(LinearGradient(colors: [Color(red: 0.13, green: 0.09, blue: 0.36), .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                let renderer = ImageRenderer(content: view)
                renderer.scale = 3
                guard let image = renderer.cgImage,
                      let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                    throw CocoaError(.fileWriteUnknown)
                }
                try png.write(to: folder.appendingPathComponent("Widget.png"))
            }
            if i == 0, let content = window.contentView, let capture = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
                content.cacheDisplay(in: content.bounds, to: capture)
                guard let png = capture.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: folder.appendingPathComponent("studio.png"))
            }
            if example.title == "Volunteer sign-up" {
                let pdf = try document.pdf()
                guard pdf.write(to: folder.appendingPathComponent("signup.pdf")) else {
                    throw CocoaError(.fileWriteUnknown)
                }
            }
            if example.title == "Catering order" {
                guard let field = form?.pdf.page(at: 0)?.annotations.first(where: { $0.widgetStringValue == "28" })
                    else { throw CocoaError(.fileReadCorruptFile) }
                field.widgetStringValue = "31"
                applyForm()
                let total = try document.widgetEntry(title: "Order", primary: "Total")
                let row = try document.tableRows(at: 0).first
                precondition(row == ["Standard", "31", "12", "372"] && total.primary.value == "$452")
            }
            if example.title == "Workshop plan" {
                saveCheckpoint()
                precondition(checkpoints[sample] != nil)
                guard let field = form?.pdf.page(at: 0)?.annotations.first(where: { $0.widgetStringValue == "31" })
                    else { throw CocoaError(.fileReadCorruptFile) }
                field.widgetStringValue = "37"
                applyForm()
                let supplies = try document.tableRows(at: 0)
                let order = try document.widgetEntry(title: "Workshop", primary: "Order total")
                let capacity = try WidgetExample.workshop.visual(from: document)
                precondition(supplies == [["Tables", "7", "126"], ["Paper packs", "4", "48"]])
                precondition(order.primary.value == "$174" && capacity == .progress(current: 37, total: 48))
                precondition(form?.pdf.string?.contains("Table 7") == true)
                restoreCheckpoint()
                let restored = try document.widgetEntry(title: "Workshop", primary: "Order total")
                precondition(restored.primary.value == "$156" && document.state["$guests"] == "31")
                precondition(form?.pdf.string?.contains("Table 7") == false)
            }
            if example.title == "Café rehearsal" {
                func findButton(_ title: String, in view: NSView) -> NSButton? {
                    if let button = view as? NSButton, button.title == title { return button }
                    for child in view.subviews {
                        if let match = findButton(title, in: child) { return match }
                    }
                    return nil
                }
                func click(_ title: String) {
                    guard let button = findButton(title, in: answer), button.isEnabled else {
                        preconditionFailure("Missing enabled button: \(title)")
                    }
                    button.performClick(nil)
                }
                click("Reveal answer")
                click("Practise again")
                let lesson = document.state
                precondition(lesson["$flip"] == "true" && lesson["$review"] == #"["An espresso, please."]"#)
                saveCheckpoint()
                click("Next phrase")
                precondition(document.state["$flip"] == "false" && document.state["$i"] == "1")
                precondition(document.state["$review"] == lesson["$review"])
                restoreCheckpoint()
                precondition(document.state == lesson)
                click("Remove from review")
                precondition(document.state["$review"] == "[]")
                click("Show question")
            }
            if example.title == "Market countdown" {
                let dates = try document.tableRows(at: 0)
                precondition(dates == [["Artwork deadline", "2027-05-04"], ["Pack stock", "2027-05-14"],
                                       ["Open market", "2027-05-16"]])
            }
            if example.title == "Studio equipment" {
                let costs = try document.tableRows(at: 0)
                precondition(costs.first == ["12 months", "413.12", "157.43"])
                precondition(costs.last == ["36 months", "146.03", "456.91"])
            }
            if example.title == "Dispatch ledger" {
                let orders = try document.tableRows(at: 0)
                let cartons = try document.widgetEntry(title: "Shipping", primary: "Cartons needed")
                precondition(orders.count == 360 && orders.first == ["PK-2641", "1", "Waiting"])
                precondition(orders.last == ["PK-3000", "4", "Waiting"] && cartons.primary.value == "30")
            }
            // Capture the AppKit representation of the same answer for local inspection.
            if destination == .pdf {
                targets.selectedSegment = 0
                switchTarget()
            }
            // Online map tiles do not participate in offline documentation captures.
            guard !document.hasMap else { continue }
            guard let stack = answer.documentView else { throw CocoaError(.fileWriteUnknown) }
            var frame = answer.bounds
            frame.size.height = min(frame.height, ceil(stack.bounds.height))
            if !answer.isFlipped { frame.origin.y = answer.bounds.maxY - frame.height }
            guard let image = answer.bitmapImageRepForCachingDisplay(in: frame) else {
                throw CocoaError(.fileWriteUnknown)
            }
            answer.cacheDisplay(in: frame, to: image)
            guard let bytes = image.representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try bytes.write(to: folder.appendingPathComponent("example-\(i).png"))
            if example.title == "Volunteer sign-up" {
                targets.selectedSegment = 1
                switchTarget()
                precondition(!applyButton.isHidden && applyButton.isEnabled)
                guard let page = pdf.document?.page(at: 0) else { throw CocoaError(.fileReadCorruptFile) }
                page.annotations.first?.widgetStringValue = "Mira"
                applyForm()
                precondition(destination == .pdf && document.state["$name"] == "\"Mira\"")
            }
        }
        try AppleDocument().specJSON.write(to: folder.appendingPathComponent("openui-spec.json"), atomically: true, encoding: .utf8)
        try AppleCatalog.prompt.write(to: folder.appendingPathComponent("prompt.txt"), atomically: true, encoding: .utf8)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let examples = try encoder.encode(Example.all)
        try ("const examples = " + String(decoding: examples, as: UTF8.self) + "\n")
            .write(to: folder.appendingPathComponent("examples.js"), atomically: true, encoding: .utf8)
    }
}

extension Studio {
    /// Keep the featured exports and documentation tied to the executable OpenUI Lang.
    private func checkWidgetExamples(in folder: URL) throws {
        let featured = Destination.widget.samples.prefix(WidgetExample.allCases.count)
        precondition(featured.map { Example.all[$0].title } == WidgetExample.allCases.map(\.rawValue))

        func snapshot(_ recipe: WidgetExample, replacing change: (String, String)? = nil) throws -> AnswerEntry {
            guard let example = Example.all.first(where: { $0.title == recipe.rawValue }) else {
                throw CocoaError(.fileNoSuchFile)
            }
            let program = change.map { example.source.replacingOccurrences(of: $0.0, with: $0.1) } ?? example.source
            let doc = try AppleDocument()
            doc.push(program)
            doc.finish()
            precondition(doc.errors.isEmpty, "\(recipe): \(doc.errors)")
            let labels = doc.widgetMetricLabels
            let entry = try doc.widgetEntry(title: example.title, primary: labels[0], secondary: labels.dropFirst().first)
            return AnswerEntry(date: entry.date, title: entry.title, primary: entry.primary, secondary: entry.secondary,
                               visual: try recipe.visual(from: doc))
        }

        let seats = try snapshot(.seats)
        let bike = try snapshot(.returns)
        let supplies = try snapshot(.supplies)
        let festival = try snapshot(.festival)
        let podcast = try snapshot(.podcast)
        let workshop = try snapshot(.workshop)
        let market = try snapshot(.market)
        precondition(workshop.visual == .progress(current: 31, total: 48))
        guard case .countdown(let marketDay) = market.visual, case .countdown(let festivalDay) = festival.visual else {
            preconditionFailure("Missing countdown")
        }
        precondition(AnswerVisual.dayDistance(marketDay, from: festivalDay) == 2)
        for entry in [seats, bike, supplies, festival, podcast, workshop, market] {
            let data = try JSONEncoder().encode(entry)
            let decoded = try JSONDecoder().decode(AnswerEntry.self, from: data)
            precondition(entry == decoded)
            try data.write(to: folder.appendingPathComponent(entry.title + ".json"), options: .atomic)
        }
        guard case .comparison("Seats by group", let groups) = seats.visual,
              case .comparison(_, let revised) = try snapshot(.seats, replacing: ("$extra = 8", "$extra = 12")).visual,
              case .countdown(let first) = festival.visual,
              case .countdown(let second) = try snapshot(.festival, replacing: ("$day = \"2027-05-14\"", "$day = \"2027-05-15\"")).visual
        else { preconditionFailure("Expected comparisons and dates") }
        precondition(groups.map(\.display) == ["96", "8", "4"] && revised.map(\.display) == ["96", "12", "4"])
        precondition(groups[1].fraction == 8.0 / 108 && revised[1].fraction == 12.0 / 112)
        precondition(AnswerVisual.dayDistance(second, from: first) == 1)
        let complete = try snapshot(.returns, replacing: ("$helmet = false", "$helmet = true"))
        precondition(bike.visual == .progress(current: 2, total: 3) && complete.visual == .progress(current: 3, total: 3))
        let restock = try snapshot(.supplies, replacing: ("$days = 3", "$days = 4"))
        precondition(supplies.visual == .list(names: ["Coffee · 4 kg bags", "Cups · 192 each", "Lids · 192 each"], total: 3))
        precondition(restock.visual == .list(names: ["Coffee · 5 kg bags", "Cups · 256 each", "Lids · 256 each"], total: 3))
        precondition(podcast.visual == nil && podcast.primary.value == "12,480")

        let sheet = VStack(spacing: 16) {
            HStack(spacing: 16) {
                WidgetSizes(entry: festival).card(.systemLarge, width: 332, height: 332)
                VStack(spacing: 16) {
                    WidgetSizes(entry: seats).card(.systemMedium, width: 332, height: 158)
                    HStack(spacing: 16) {
                        WidgetSizes(entry: bike).card(.systemSmall, width: 158, height: 158)
                        WidgetSizes(entry: supplies).card(.systemSmall, width: 158, height: 158)
                    }
                }
            }
            WidgetSizes(entry: podcast).card(.systemExtraLarge, width: 680, height: 332)
        }
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 3
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: folder.appendingPathComponent("WidgetLayouts.png"), options: .atomic)
    }
}

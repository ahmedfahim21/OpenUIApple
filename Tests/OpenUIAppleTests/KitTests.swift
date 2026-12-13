import AppKit
import MapKit
import PDFKit
import Testing
@testable import OpenUIApple

/// Swift Charts, PDFKit documents and MapKit services.
@MainActor
@Suite(.serialized)
struct KitTests {
    private func load(_ source: String, tools: [AppleTool] = []) throws -> AppleDocument {
        _ = NSApplication.shared
        let model = try AppleDocument(components: [], tools: tools)
        model.push(source)
        model.finish()
        return model
    }

    private func views<T: NSView>(_ type: T.Type, in root: NSView) -> [T] {
        (root as? T).map { [$0] } ?? [] + root.subviews.flatMap { views(type, in: $0) }
    }

    private func shown(_ doc: AppleDocument) -> AnswerView {
        let view = AnswerView()
        view.frame = NSRect(x: 0, y: 0, width: 640, height: 900)
        doc.onChange = { [weak doc] in if let doc { view.display(doc) } }
        view.display(doc)
        view.layoutSubtreeIfNeeded()
        return view
    }

    private func annotations(_ pdf: PDFDocument) -> [PDFAnnotation] {
        (0..<pdf.pageCount).flatMap { pdf.page(at: $0)?.annotations ?? [] }
    }

    private func settle(_ doc: AppleDocument) async throws {
        for _ in 0..<200 where !doc.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(2)) }
        try #require(doc.pendingTools.isEmpty)
    }

    // MARK: AppKit layout

    /// A model may write a long value, such as both periods and a share. It wraps inside its card instead of being cut off.
    @Test func longMetricValuesWrapInsideTheirCard() throws {
        let long = "12,480 / 48,612 · 25.7%"
        let doc = try load("""
        root = Row([Card([Metric("Listeners", "\(long)")]), Card([Metric("Hours", "648 / 2,892 · 22.4%")]), Card([Metric("Short", "4")])])
        """)
        #expect(doc.errors.isEmpty)
        let view = shown(doc)
        let fields = views(NSTextField.self, in: view)
        let value = try #require(fields.first { $0.stringValue == long })
        let short = try #require(fields.first { $0.stringValue == "4" })
        let card = try #require(value.superview)
        // The text, measured by its alignment rectangle, stays inside its card, and all of it fits the height it was given.
        let text = value.alignmentRect(forFrame: value.frame)
        #expect(text.minX >= -0.5 && text.maxX <= card.bounds.width + 0.5)
        let needed = value.cell!.cellSize(forBounds: NSRect(x: 0, y: 0, width: value.frame.width, height: .greatestFiniteMagnitude)).height
        #expect(needed <= value.frame.height + 1)
        // It took more than one line, while a short value keeps one.
        #expect(value.frame.height > short.frame.height * 1.5)
        #expect(value.lineBreakMode == .byWordWrapping)
    }

    // MARK: Swift Charts

    @Test func chartsValidateTheirSeries() throws {
        let doc = try load("""
        root = Column([line, area, pie, bars])
        line = LineChart(["Jan", "Feb", "Mar"], {Actual: [4, 6, 5], Budget: [5, 5, 5]})
        area = AreaChart(["Jan", "Feb", "Mar"], [1, 2, 3])
        pie = PieChart(["Rent", "Food"], [1200, 400])
        bars = BarChart(["Q1", "Q2"], {North: [3, 4], South: [2, 5]})
        """)
        #expect(doc.errors.isEmpty)
        #expect(doc.blocks.map { ChartData($0).series.count } == [2, 1, 1, 2])
        #expect(doc.blocks[0].lines == ["Jan   Actual 4 · Budget 5", "Feb   Actual 6 · Budget 5", "Mar   Actual 5 · Budget 5"])

        let bad = try load("""
        root = Column([LineChart(["A", "B"], [1]), BarChart(["A"], [-1]), PieChart(["A", "B"], [0, 0])])
        """)
        #expect(bad.errors == ["LineChart needs one value per label.", "BarChart values must be zero or more.", "PieChart needs a positive total."])
        // A PieChart takes a plain list, so the parser rejects named series before the renderer sees them.
        let series = try load(#"root = PieChart(["A", "B"], {x: [1, 2]})"#)
        #expect(series.issues.first?.code == "type-mismatch")
    }

    @Test func chartsRenderInAppKitAndAsVectorTextInThePDF() throws {
        let doc = try load(#"root = Card([Heading("Spending"), LineChart(["January", "February"], [310, 280]), PieChart(["Rent", "Groceries"], [1200, 400])])"#)
        let view = shown(doc)
        let hosts = views(ChartHost.self, in: view)
        try #require(hosts.count == 2)
        for host in hosts {
            #expect(host.constraints.contains { $0.isActive && $0.firstAttribute == .height && $0.constant == host.rootView.height })
            #expect(host.accessibilityLabel() == host.rootView.data.lines.joined(separator: ", "))
        }
        #expect(hosts[0].rootView.data.labels == ["January", "February"])
        let text = try #require(doc.pdf().page(at: 0)?.string)
        // The chart is drawn, not rasterized: its axis labels and legend are real text in the PDF.
        #expect(text.contains("January") && text.contains("February") && text.contains("Groceries"))
    }

    // MARK: PDFKit

    @Test func radioAndTextAreaRoundTripThroughThePDF() throws {
        let doc = try load("""
        $shift = "Morning"
        $notes = ""
        $other = "unchanged"
        root = Form([Radio("Shift", ["Morning", "Evening", "Night"], $shift), TextArea("Notes", $notes), Text($other)])
        """)
        #expect(doc.errors.isEmpty)
        let view = shown(doc)
        let radios = views(NSButton.self, in: view).filter { $0.title == "Evening" }
        let evening = try #require(radios.first)
        evening.performClick(nil)
        #expect(doc.state["$shift"] == "\"Evening\"")

        let form = try doc.makeForm()
        let widgets = annotations(form.pdf).filter { $0.widgetControlType == .radioButtonControl }
        #expect(widgets.map(\.buttonWidgetStateString) == ["Morning", "Evening", "Night"])
        #expect(widgets.map(\.buttonWidgetState) == [.offState, .onState, .offState])
        #expect(Set(widgets.map(\.fieldName)).count == 1)
        let notes = try #require(annotations(form.pdf).first { $0.widgetFieldType == .text })
        #expect(notes.isMultiline)
        #expect(form.fieldCount == 2)

        for widget in widgets { widget.buttonWidgetState = widget.buttonWidgetStateString == "Night" ? .onState : .offState }
        notes.widgetStringValue = "Key under the mat"
        let before = doc.state
        try form.apply()
        #expect(doc.state["$shift"] == "\"Night\"")
        #expect(doc.state["$notes"] == "\"Key under the mat\"")
        #expect(doc.state.filter { $0.key != "$shift" && $0.key != "$notes" } == before.filter { $0.key != "$shift" && $0.key != "$notes" })
    }

    @Test func signaturePrintsAFieldUntilSignedThenTheInk() throws {
        let doc = try load("""
        $signature = []
        root = Card([Signature("Tenant", $signature), Text(@Count($signature) > 0 ? "Signed" : "Waiting")])
        """)
        #expect(doc.errors.isEmpty)
        let view = shown(doc)
        let pad = try #require(views(SignaturePad.self, in: view).first)
        let clear = try #require(views(NSButton.self, in: view).first { $0.title == "Clear signature" })
        #expect(!clear.isEnabled)
        #expect(annotations(try doc.pdf()).contains { $0.widgetFieldType == .signature })

        pad.onChange?([[CGPoint(x: 0.1, y: 0.4), CGPoint(x: 0.5, y: 0.6), CGPoint(x: 0.9, y: 0.3)]])
        #expect(doc.blocks[1].lines == ["Signed"])
        #expect(clear.isEnabled)
        let ink = try #require(annotations(try doc.pdf()).first { $0.type == "Ink" })
        #expect(ink.paths?.count == 1)
        #expect(!annotations(try doc.pdf()).contains { $0.widgetFieldType == .signature })

        clear.performClick(nil)
        #expect(doc.state["$signature"] == "[]" && pad.strokes.isEmpty && !clear.isEnabled)

        let wrong = try load(#"root = Signature("Tenant", "yes")"#)
        #expect(wrong.errors == ["Signature needs a list of strokes, [] until signed."])
    }

    @Test func stampWatermarkAndPageBreakShapeThePrintedPages() throws {
        let doc = try load("""
        $paid = false
        root = Card([Heading("Invoice"), stamp, Watermark($paid ? "" : "Draft"), PageBreak(), Text("Terms")])
        stamp = Stamp($paid ? "Paid" : "", "positive")
        """)
        #expect(doc.errors.isEmpty)
        let view = shown(doc)
        let stamp = try #require(views(StampView.self, in: view).first)
        #expect(stamp.superview?.isHidden == true)

        let draft = try doc.pdf()
        #expect(draft.pageCount == 2)
        #expect(draft.page(at: 0)?.string?.contains("DRAFT") == true)
        #expect(draft.page(at: 1)?.string?.contains("DRAFT") == true)
        #expect(draft.page(at: 0)?.string?.contains("PAID") == false)

        doc.edit("$paid", .bool(true))
        #expect(stamp.superview?.isHidden == false && stamp.text == "Paid")
        let paid = try doc.pdf()
        #expect(paid.page(at: 0)?.string?.contains("PAID") == true)
        #expect(paid.page(at: 0)?.string?.contains("DRAFT") == false)

        let wrong = try load(#"root = Stamp("Paid", "green")"#)
        #expect(wrong.errors == ["Unknown tone for Stamp."])
    }

    @Test func highlightsMarkQuotesInAnExistingPDF() throws {
        let lease = try load("""
        root = Card([Heading("Residential lease"), Text("The tenant must give sixty days written notice before moving out. Rent is due on the first of each month. Pets are not permitted without the landlord's written consent.")])
        """).pdf()
        let review = try load("""
        root = Card([notice, pets, missing])
        notice = Highlight("give sixty days   written notice", "Longer than the usual thirty days.", "warning")
        pets = Highlight("without the landlord’s written consent", "Ask before adopting.", "info")
        missing = Highlight("break clause", "Not in this lease.", "")
        """)
        #expect(review.errors.isEmpty)
        let issues = review.annotate(lease)
        #expect(issues.map(\.code) == ["quote-not-found"])
        #expect(issues.map(\.statementId) == ["missing"])
        let marks = annotations(lease)
        let highlights = marks.filter { $0.type == "Highlight" }
        #expect(highlights.count >= 2)
        #expect(Set(highlights.map(\.contents)) == ["Longer than the usual thirty days.", "Ask before adopting."])
        #expect(marks.filter { $0.type == "Text" }.map(\.contents) == ["Longer than the usual thirty days.", "Ask before adopting."])

        let empty = try load(#"root = Highlight("  ", "note", "")"#)
        #expect(empty.errors == ["Highlight needs a quote."])
    }

    // MARK: MapKit

    /// Offline stand-ins: places on a grid, routes that take one minute per kilometre.
    private var offline: MapLookup {
        let known = ["Depot": (52.50, 13.40), "Café Rosa": (52.51, 13.42), "Bookshop": (52.52, 13.40)]
        return MapLookup(
            search: { name, _ in
                guard let spot = known[name] else { throw MapError("No place matches “" + name + "”") }
                return Pin(name: name, latitude: spot.0, longitude: spot.1)!
            },
            route: { from, to, walking in
                let meters = from.location.distance(from: to.location)
                let middle = Pin(name: "·", latitude: (from.latitude + to.latitude) / 2, longitude: from.longitude)!
                return Leg(seconds: meters / 1000 * 60 * (walking ? 12 : 1), meters: meters,
                           path: [Pin(name: "·", latitude: from.latitude, longitude: from.longitude)!, middle,
                                  Pin(name: "·", latitude: to.latitude, longitude: to.longitude)!])
            },
            nearby: { query, center, _ in
                (1...10).map { Pin(name: query + " \($0)", latitude: center.latitude + Double(11 - $0) * 0.001, longitude: center.longitude)! }
            },
            snapshot: { _, size in
                let context = CGContext(data: nil, width: Int(size.width * 2), height: Int(size.height * 2), bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.setFillColor(gray: 0.9, alpha: 1)
                context.fill(CGRect(x: 0, y: 0, width: size.width * 2, height: size.height * 2))
                return MapPicture(image: context.makeImage()!) { _ in CGPoint(x: size.width / 2, y: size.height / 2) }
            }
        )
    }

    @Test func directionsGiveTimesLegsAndAPathForTheRoute() async throws {
        let doc = try load("""
        trip = Query("directions", {stops: ["Depot", "Café Rosa", ["Clinic", 52.53, 13.41]], mode: "driving"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
        root = Card([Metric("Drive", trip.minutes), Table(["From", "To", "Minutes"], @Each(trip.legs, "l", [l.from, l.to, l.minutes])), Route(trip.stops, trip.path)])
        """, tools: AppleTool.maps(using: offline))
        try await settle(doc)
        #expect(doc.errors.isEmpty && doc.toolFailures.isEmpty)
        let rows = doc.blocks[1]["rows"].array.map { $0.array.map(\.text) }
        #expect(rows.map { Array($0.prefix(2)) } == [["Depot", "Café Rosa"], ["Café Rosa", "Clinic"]])
        let total = try #require(doc.blocks[0].value.number)
        #expect(total > 0 && abs(total - rows.compactMap { Double($0[2]) }.reduce(0, +)) < 0.2)
        let route = doc.blocks[2]
        #expect(route.pins.map(\.name) == ["Depot", "Café Rosa", "Clinic"])
        #expect(route.path.count == 6)

        let view = shown(doc)
        let map = try #require(views(AnswerMap.self, in: view).first)
        let line = try #require(map.overlays.first as? MKPolyline)
        #expect(line.pointCount == 6)
        #expect(map.annotations.count == 3)
    }

    @Test func mapToolsAskAppleMapsOnceForARepeatedLeg() async throws {
        var lookup = offline
        var asked = 0
        let route = lookup.route
        lookup.route = { from, to, walking in
            asked += 1
            return try await route(from, to, walking)
        }
        let tools = AppleTool.maps(using: lookup)
        let source = """
        t = Query("directions", {stops: ["Depot", "Bookshop"]}, {minutes: 0})
        root = Metric("Drive", t.minutes)
        """
        let doc = try load(source, tools: tools)
        try await settle(doc)
        doc.reset()
        doc.push(source)
        doc.finish()
        try await settle(doc)
        #expect(doc.toolFailures.isEmpty)
        #expect((doc.blocks[0].value.number ?? 0) > 0)
        #expect(asked == 1)
    }

    @Test func mapToolsReportBadInputInsteadOfGuessing() async throws {
        let doc = try load("""
        a = Query("places", {names: ["Depot", "Atlantis"]}, [])
        b = Query("directions", {stops: ["Depot", "Bookshop"], mode: "flying"}, {})
        root = Map(a)
        """, tools: AppleTool.maps(using: offline))
        try await settle(doc)
        #expect(doc.toolFailures["a"] == "No place matches “Atlantis”")
        #expect(doc.toolFailures["b"] == "mode must be driving or walking")
    }

    @Test func nearbyReturnsTheClosestEightWithDistances() async throws {
        let doc = try load("""
        spots = Query("nearby", {query: "Pharmacy", near: ["Hotel", 52.5, 13.4], meters: 1500}, {pins: [], rows: [], count: 0})
        root = Card([Metric("Found", spots.count), Map(spots.pins), Table(["Name", "Distance"], spots.rows)])
        """, tools: AppleTool.maps(using: offline))
        try await settle(doc)
        #expect(doc.errors.isEmpty && doc.toolFailures.isEmpty)
        #expect(doc.blocks[0].value.number == 8)
        #expect(doc.blocks[1].pins.map(\.name) == (3...10).reversed().map { "Pharmacy \($0)" })
        // Distances follow the Mac's locale, such as "110 m" or "350 ft", so compare with MapKit's own formatting.
        let formatter = MKDistanceFormatter()
        formatter.unitStyle = .abbreviated
        let hotel = CLLocation(latitude: 52.5, longitude: 13.4)
        let expected = doc.blocks[1].pins.map { [$0.name, formatter.string(fromDistance: CLLocation(latitude: $0.latitude, longitude: $0.longitude).distance(from: hotel))] }
        #expect(doc.blocks[2]["rows"].array.map { $0.array.map(\.text) } == expected)
    }

    @Test func areaDrawsACircleAndMapsPrintAsImagesAfterASnapshot() async throws {
        let doc = try load("""
        root = Card([Heading("Delivery zone"), Area("Free delivery", 52.5, 13.4, 2000), Route([["Depot", 52.5, 13.4], ["Café", 52.51, 13.42]])])
        """)
        #expect(doc.errors.isEmpty)
        let view = shown(doc)
        let maps = views(AnswerMap.self, in: view)
        let viewport = try #require(maps.first)
        viewport.mapViewDidFinishRenderingMap(viewport, fullyRendered: true)
        #expect(viewport.isFullyRendered)
        viewport.mapViewWillStartRenderingMap(viewport)
        #expect(!viewport.isFullyRendered)
        viewport.mapViewDidFinishRenderingMap(viewport, fullyRendered: false)
        #expect(!viewport.isFullyRendered)
        let circle = try #require(maps.flatMap(\.overlays).compactMap { $0 as? MKCircle }.first)
        #expect(circle.radius == 2000)

        #expect(try doc.pdf().page(at: 0)?.string?.contains("within 2000 m") == true)
        try await doc.snapshotMaps(using: offline)
        #expect(doc.mapImages.count == 2)
        let printed = try doc.pdf()
        let text = (0..<printed.pageCount).compactMap { printed.page(at: $0)?.string }.joined(separator: "\n")
        #expect(!text.contains("within 2000 m"))
        // PDFKit extracts the numbered legend with single spaces.
        #expect(text == "Delivery zone\n1 Free delivery\n1 Depot\n2 Café")

        let wrong = try load(#"root = Area("Zone", 52.5, 13.4, 0)"#)
        #expect(wrong.errors == ["Area needs a label, a valid point and a radius from 1 to 100,000 meters."])
    }
}

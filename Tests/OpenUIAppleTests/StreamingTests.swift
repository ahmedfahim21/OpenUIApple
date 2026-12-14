import AppKit
import Testing
@testable import OpenUIApple

@MainActor
@Suite(.serialized)
struct StreamingTests {
    private func mount() throws -> (AppleDocument, AnswerView, NSWindow) {
        _ = NSApplication.shared
        let model = try AppleDocument(components: [], onAction: { _ in Testing.Issue.record("Unexpected host event") })
        let answer = AnswerView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 600),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = answer
        model.onChange = { [weak model, weak answer] in
            if let model { answer?.display(model) }
        }
        return (model, answer, window)
    }

    @Test func fieldEditorSurvivesLateContent() throws {
        let (model, answer, window) = try mount()
        model.push("""
        $who = "Mira"
        root = Column([name, note, email])
        name = Input("Name", $who)

        """)
        func inputs(_ view: NSView) -> [NSTextField] {
            if let field = view as? NSTextField, field.isEditable { return [field] }
            return view.subviews.flatMap { inputs($0) }
        }
        let name = try #require(inputs(answer).first)
        #expect(name.accessibilityLabel() == "Name")
        #expect(window.makeFirstResponder(name))
        let editor = try #require(name.currentEditor())
        editor.selectedRange = NSRange(location: 1, length: 2)
        for chunk in ["note = Text(\"Wel", "come 👋\")\n", "email = Input(\"Email\", \"\")"] {
            model.push(chunk)
            #expect(window.firstResponder === editor)
            #expect(editor.selectedRange == NSRange(location: 1, length: 2))
            #expect(inputs(answer).first === name)
        }
        model.finish()
        #expect(model.errors.isEmpty)
        window.contentView?.layoutSubtreeIfNeeded()
        window.recalculateKeyViewLoop()
        window.selectKeyView(following: name)
        let email = try #require(inputs(answer).last)
        #expect(email !== name && email.accessibilityLabel() == "Email")
        #expect(email.currentEditor() != nil)
    }

    @Test func interruptedStreamAndInvalidInputCanRecover() async throws {
        enum Interrupted: Error { case disconnected }
        let model = try AppleDocument(components: [], onAction: { _ in Testing.Issue.record("Unexpected host event") })
        let stream = AsyncThrowingStream<String, Error> { continuation in
            continuation.yield("root = Text(\"First answer\")\n")
            continuation.finish(throwing: Interrupted.disconnected)
        }
        do {
            try await model.consume(stream)
            Testing.Issue.record("Missing transport error")
        } catch Interrupted.disconnected {
            #expect(model.blocks.first?.lines == ["First answer"])
            #expect(!model.hostReady)
        }
        model.reset()
        model.push("root = Column([missing])")
        model.finish()
        #expect(!model.errors.isEmpty)
        model.reset()
        for character in "root = Text(\"Recovered 👩🏽‍💻\")" { model.push(String(character)) }
        model.finish()
        #expect(model.errors.isEmpty)
        #expect(model.blocks.first?.lines == ["Recovered 👩🏽‍💻"])
        #expect(model.state.isEmpty)
    }

    // Run release-mode budgets separately from functional tests. Include parsing and native layout.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["OPENUI_BENCH"] == "1"))
    func benchmark() throws {
        for count in [12, 100] {
            let names = (1...count).map { "line\($0)" }
            let source = "root = Column([Heading(\"Orders\"), " + names.joined(separator: ", ") + "])\n" +
                names.map { "\($0) = Text(\"Order \($0) ready for pickup\")\n" }.joined()
            var first = [Double](), total = [Double](), pushes = [Double]()
            let clock = ContinuousClock()
            func ms(_ instant: ContinuousClock.Instant) -> Double {
                let time = instant.duration(to: clock.now).components
                return Double(time.seconds) * 1000 + Double(time.attoseconds) / 1e15
            }
            for run in 0...10 {
                try autoreleasepool {
                    let (model, view, window) = try mount()
                    var rest = source[...]
                    var mounted = false
                    let start = clock.now
                    while !rest.isEmpty {
                        let piece = String(rest.prefix(64))
                        rest = rest.dropFirst(piece.count)
                        let tick = clock.now
                        model.push(piece)
                        window.contentView?.layoutSubtreeIfNeeded()
                        if run > 0 { pushes.append(ms(tick)) }
                        if !mounted && !view.stack.arrangedSubviews.isEmpty {
                            mounted = true
                            if run > 0 { first.append(ms(start)) }
                        }
                    }
                    model.finish()
                    window.contentView?.layoutSubtreeIfNeeded()
                    if run > 0 { total.append(ms(start)) }
                    try #require(mounted)
                    try #require(model.errors.isEmpty)
                    try #require(view.stack.arrangedSubviews.count == count + 1)
                }
            }
            func percentile(_ values: [Double], _ p: Double) -> String {
                String(format: "%.2f", values.sorted()[Int(ceil(Double(values.count) * p)) - 1])
            }
            // Leave headroom for shared CI machines without accepting a sustained stall.
            let p95 = pushes.sorted()[Int(ceil(Double(pushes.count) * 0.95)) - 1]
            #expect(p95 < (count == 12 ? 30 : 80), "p95 chunk time \(p95) ms for \(count) controls")
            #expect(first.sorted()[first.count / 2] < 50)
            #expect(total.sorted()[total.count / 2] < (count == 12 ? 150 : 2000))
            var usage = rusage()
            try #require(getrusage(RUSAGE_SELF, &usage) == 0)
            print("processPeakMiB=\(usage.ru_maxrss / 1_048_576) rows=\(count + 1) bytes=\(source.utf8.count) firstP50ms=\(percentile(first, 0.5)) pushP95ms=\(percentile(pushes, 0.95)) totalP50ms=\(percentile(total, 0.5))")
        }
    }
}

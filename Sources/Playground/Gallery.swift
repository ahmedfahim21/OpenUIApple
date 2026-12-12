import AppKit
import PDFKit
import OpenUIApple

extension Studio {
    /// Generate documentation from the same programs that ship in the playground.
    func generateExamples() async throws {
        let folder = URL(fileURLWithPath: ".build/gallery", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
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
        for (i, example) in Example.all.enumerated() {
            sample = i
            loadExample()
            document.reset()
            for chunk in example.source.split(separator: "\n") { document.push(chunk + "\n") }
            document.finish()
            for _ in 0..<500 where !document.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
            precondition(document.pendingTools.isEmpty, "Timed out loading \(example.title)")
            precondition(document.toolFailures.isEmpty)
            precondition(document.errors.isEmpty, "\(example.title): \(document.errors)")
            window.contentView?.layoutSubtreeIfNeeded()
            precondition(answer.bounds.width > 450, "Missing preview width")
            if i == 0, let content = window.contentView, let capture = content.bitmapImageRepForCachingDisplay(in: content.bounds) {
                content.cacheDisplay(in: content.bounds, to: capture)
                guard let png = capture.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                try png.write(to: folder.appendingPathComponent("studio.png"))
            }
            if example.title == "Registration form" {
                let pdf = try document.pdf()
                guard pdf.write(to: folder.appendingPathComponent("registration.pdf")) else {
                    throw CocoaError(.fileWriteUnknown)
                }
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
            if example.title == "Registration form" {
                targets.selectedSegment = 1
                switchTarget()
                precondition(!applyButton.isHidden && applyButton.isEnabled)
                guard let page = pdf.document?.page(at: 0) else { throw CocoaError(.fileReadCorruptFile) }
                page.annotations.first?.widgetStringValue = "Mira"
                applyForm()
                precondition(targets.selectedSegment == 0 && document.state["$name"] == "\"Mira\"")
            }
        }
        try document.specJSON.write(to: folder.appendingPathComponent("openui-spec.json"), atomically: true, encoding: .utf8)
        try AppleCatalog.prompt.write(to: folder.appendingPathComponent("prompt.txt"), atomically: true, encoding: .utf8)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let examples = try encoder.encode(Example.all)
        try ("const examples = " + String(decoding: examples, as: UTF8.self) + "\n")
            .write(to: folder.appendingPathComponent("examples.js"), atomically: true, encoding: .utf8)
    }
}

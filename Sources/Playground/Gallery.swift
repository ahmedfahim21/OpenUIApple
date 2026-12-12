import AppKit
import OpenUIApple

extension Studio {
    /// Generate documentation from the same programs that ship in the playground.
    func generateExamples() throws {
        let folder = URL(fileURLWithPath: ".build/gallery", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        window.appearance = NSAppearance(named: .aqua)
        answer.drawsBackground = true
        answer.backgroundColor = .windowBackgroundColor
        for (i, example) in Example.all.enumerated() {
            sample = i
            loadExample()
            document.reset()
            for chunk in example.source.split(separator: "\n") { document.push(chunk + "\n") }
            document.finish()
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
            guard let image = answer.bitmapImageRepForCachingDisplay(in: answer.bounds) else {
                throw CocoaError(.fileWriteUnknown)
            }
            answer.cacheDisplay(in: answer.bounds, to: image)
            guard let bytes = image.representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try bytes.write(to: folder.appendingPathComponent("example-\(i).png"))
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

import AppKit
import OpenUIApple

extension Studio {
    /// Generate documentation from the same programs that ship in the playground.
    func generateExamples() throws {
        let folder = URL(fileURLWithPath: "docs", isDirectory: true)
        window.appearance = NSAppearance(named: .aqua)
        for (i, example) in Example.all.enumerated() {
            document.reset()
            for character in example.source { document.push(String(character)) }
            document.finish()
            precondition(document.errors.isEmpty, "\(example.title): \(document.errors)")
            window.contentView?.layoutSubtreeIfNeeded()
            precondition(answer.bounds.width > 450, "Missing preview width")
            if i == 1 {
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
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let examples = try encoder.encode(Example.all)
        try ("const examples = " + String(decoding: examples, as: UTF8.self) + "\n")
            .write(to: folder.appendingPathComponent("examples.js"), atomically: true, encoding: .utf8)
    }
}

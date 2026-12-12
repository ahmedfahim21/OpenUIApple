import AppKit
import OpenUIApple

final class StudioBackground: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
    }
}

final class Canvas: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSGradient(colors: [.systemIndigo.withAlphaComponent(0.34), .systemTeal.withAlphaComponent(0.16),
                            .systemBlue.withAlphaComponent(0.22)])?.draw(in: bounds, angle: 32)
    }
}

extension Studio {
    func browser() -> NSStackView {
        let side = NSStackView()
        side.orientation = .vertical
        side.alignment = .leading
        side.spacing = 8
        let title = NSTextField(labelWithString: "  Examples")
        title.font = .systemFont(ofSize: 13)
        title.textColor = .secondaryLabelColor
        side.addArrangedSubview(title)
        side.setCustomSpacing(18, after: title)
        let icons = ["waveform", "airplane", "checklist", "person.text.rectangle", "chart.bar", "map", "rectangle.on.rectangle"]
        for (i, sample) in Example.all.enumerated() {
            let button = NSButton(title: "  " + sample.title, target: self, action: #selector(choose(_:)))
            button.image = NSImage(systemSymbolName: icons[i], accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.alignment = .left
            button.tag = i
            button.isBordered = false
            button.font = .systemFont(ofSize: 14)
            button.wantsLayer = true
            button.layer?.cornerRadius = 8
            button.setButtonType(.toggle)
            button.widthAnchor.constraint(equalToConstant: 160).isActive = true
            button.heightAnchor.constraint(equalToConstant: 31).isActive = true
            sampleButtons.append(button)
            side.addArrangedSubview(button)
        }
        side.addArrangedSubview(NSView())
        let copy = NSButton(title: "Copy model prompt", target: self, action: #selector(copyPrompt))
        copy.toolTip = "Copy the component signatures and streaming instructions"
        side.addArrangedSubview(copy)
        return side
    }

    @objc func copyPrompt() {
        NSPasteboard.general.clearContents()
        if !NSPasteboard.general.setString(AppleCatalog.prompt, forType: .string) { NSSound.beep() }
    }

    @objc func choose(_ sender: NSButton) {
        sample = sender.tag
        targets.selectedSegment = 0
        loadExample()
    }

    func highlight() {
        guard let storage = editor.textStorage, !editor.hasMarkedText() else { return }
        storage.beginEditing()
        storage.addAttribute(.foregroundColor, value: NSColor.textColor, range: NSRange(location: 0, length: storage.length))
        for (pattern, color) in [(#"\b[A-Z]\w*|@\w+"#, NSColor.systemIndigo),
                                 (#"\$\w+"#, .systemBrown),
                                 (#""(?:[^"\\]|\\.)*""#, .systemGreen.blended(withFraction: 0.35, of: .labelColor) ?? .systemGreen)] {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { preconditionFailure(pattern) }
            for match in regex.matches(in: editor.string, range: NSRange(location: 0, length: storage.length)) {
                storage.addAttribute(.foregroundColor, value: color, range: match.range)
            }
        }
        storage.endEditing()
    }
}

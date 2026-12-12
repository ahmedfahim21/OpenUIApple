import AppKit
import OpenUIApple

final class Canvas: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        dirtyRect.fill()
    }
}

extension Studio: NSTableViewDelegate, NSTableViewDataSource {
    func browser() -> NSView {
        let sidebar = NSView()
        let title = NSTextField(labelWithString: "Playground")
        title.font = .systemFont(ofSize: 21)
        let group = NSTextField(labelWithString: "Examples")
        group.textColor = .secondaryLabelColor
        group.font = .systemFont(ofSize: 12)
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        sampleList.addTableColumn(NSTableColumn(identifier: .init("sample")))
        sampleList.style = .sourceList
        sampleList.headerView = nil
        sampleList.backgroundColor = .clear
        sampleList.rowHeight = 36
        sampleList.allowsEmptySelection = false
        sampleList.delegate = self
        sampleList.dataSource = self
        sampleList.autoresizingMask = [.width]
        sampleList.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        scroll.documentView = sampleList
        let copy = NSButton(title: "  Copy model prompt", target: self, action: #selector(copyPrompt))
        copy.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)
        copy.imagePosition = .imageLeading
        copy.isBordered = false
        copy.contentTintColor = .secondaryLabelColor
        for view in [title, group, scroll, copy] {
            sidebar.addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: sidebar.safeAreaLayoutGuide.topAnchor, constant: 16),
            title.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 20),
            group.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 26),
            group.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            scroll.leadingAnchor.constraint(equalTo: sidebar.leadingAnchor, constant: 4),
            scroll.trailingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: -4),
            scroll.topAnchor.constraint(equalTo: group.bottomAnchor, constant: 6),
            scroll.bottomAnchor.constraint(equalTo: copy.topAnchor, constant: -12),
            copy.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            copy.bottomAnchor.constraint(equalTo: sidebar.bottomAnchor, constant: -22)
        ])
        return sidebar
    }

    func numberOfRows(in tableView: NSTableView) -> Int { Example.all.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let icons = ["waveform", "airplane", "checklist", "person.text.rectangle", "chart.bar", "map", "rectangle.on.rectangle", "bolt"]
        let image = NSImageView()
        image.image = NSImage(systemSymbolName: icons[row], accessibilityDescription: nil)
        image.symbolConfiguration = .init(pointSize: 15, weight: .regular)
        image.contentTintColor = .controlAccentColor
        image.widthAnchor.constraint(equalToConstant: 22).isActive = true
        let text = NSTextField(labelWithString: Example.all[row].title)
        text.font = .systemFont(ofSize: 14)
        let cell = NSStackView(views: [image, text, NSView()])
        cell.spacing = 8
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let index = sampleList.selectedRow
        guard index >= 0, sample != index else { return }
        sample = index
        targets.selectedSegment = 0
        loadExample()
    }

    @objc func copyPrompt() {
        NSPasteboard.general.clearContents()
        if !NSPasteboard.general.setString(AppleCatalog.prompt, forType: .string) { NSSound.beep() }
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

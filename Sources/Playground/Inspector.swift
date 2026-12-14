import AppKit
import OpenUIApple

/// Intercept only successful Option-clicks inside this window's answer.
final class StudioWindow: NSWindow {
    var pick: ((NSView) -> Bool)?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, event.modifierFlags.contains(.option),
           let contentView, let view = contentView.hitTest(event.locationInWindow),
           pick?(view) == true { return }
        super.sendEvent(event)
    }
}

extension Studio {
    func configureInspector() {
        appearancePicker.isHidden = true
        appearancePicker.setAccessibilityLabel("Component appearance")
        componentPicker.addItem(withTitle: "Document overview")
        componentPicker.target = self
        componentPicker.action = #selector(selectComponent)
        componentPicker.toolTip = "Option-click a rendered control to inspect its live value."
        componentPicker.setAccessibilityLabel("Inspect component")
        componentPicker.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        window.pick = { [weak self] view in
            guard let self, let key = answer.inspectionKey(for: view) else { return false }
            inspect(key)
            return true
        }
    }

    @objc func selectComponent() {
        inspect(componentPicker.selectedItem?.representedObject as? String)
    }

    func inspect(_ key: String?) {
        inspectedKey = key
        inspectorItem.isCollapsed = false
        renderInspector(reveal: true)
    }

    func renderInspector(reveal: Bool = false) {
        let rows = answer.inspectableRows
        if rows.map(\.key) != inspectedKeys || rows.map(\.title) != inspectedTitles {
            inspectedKeys = rows.map(\.key)
            inspectedTitles = rows.map(\.title)
            componentPicker.removeAllItems()
            componentPicker.addItem(withTitle: "Document overview")
            for (index, row) in rows.enumerated() {
                // addItem(withTitle:) silently skips duplicate titles.
                let item = NSMenuItem(title: "\(index + 1)   \(row.title)", action: nil, keyEquivalent: "")
                item.representedObject = row.key
                componentPicker.menu?.addItem(item)
            }
        }
        componentPicker.isEnabled = !rows.isEmpty
        var groups = [[String]]()
        if let key = inspectedKey, let position = inspectedKeys.firstIndex(of: key),
           let detail = answer.inspect(key, reveal: reveal) {
            componentPicker.selectItem(at: position + 1)
            appearancePicker.isHidden = !["Symbol", "Flashcard", "Diagram", "Comparison", "Timeline", "RankedList",
                                          "Calendar", "Accordion", "Tabs", "SuggestionChips", "TreeView", "Citation",
                                          "ImageGallery"].contains(detail.component) || detail.statement == detail.component
            let appearance = appearances[detail.statement]
            appearancePicker.selectedSegment = appearance == .darkAqua ? 2 : appearance == .aqua ? 1 : 0
            let phase = detail.partial ? "Partial" : (streaming ? "Mounted while streaming" : "Mounted")
            var fields = ["\(detail.component)  ·  \(detail.nativeClass)", phase]
            if let field = detail.field { fields.append("Field  \(field)") }
            if let value = detail.value { fields.append("Value  \(value)") }
            if let message = detail.validation { fields.append("Validation  \(message)") }
            groups.append(fields)
            if !detail.properties.isEmpty { groups.append(["Properties"] + detail.properties) }
            if reveal { revealDeclaration(detail.statement) }
        } else {
            appearancePicker.isHidden = true
            componentPicker.selectItem(at: 0)
            if !streaming { inspectedKey = nil }
            if !answer.isHidden { groups.append(["Option-click a control to inspect it."]) }
            groups.append(document.state.sorted { $0.key < $1.key }.map { "\($0.key) = \($0.value)" })
        }
        if !document.issues.isEmpty { groups.append(["Document diagnostics"] + document.issues.map { $0.severity.rawValue + " · " + $0.description }) }
        if let patch = appliedPatch { groups.append(["Applied follow-up", patch]) }
        if let lastEvent { groups.append(["Last host event", lastEvent]) }
        if inspectedKey == nil { groups.append(document.nodes) }
        let text = groups.filter { !$0.isEmpty }.map { $0.joined(separator: "\n") }.joined(separator: "\n\n")
        if inspector.string != text { inspector.string = text }
        if reveal { inspector.scrollToBeginningOfDocument(nil) }
    }

    private func revealDeclaration(_ statement: String) {
        let name = NSRegularExpression.escapedPattern(for: statement)
        let range = (editor.string as NSString).range(of: "(?m)^[ \\t]*\(name)[ \\t]*=[^\\n]*", options: .regularExpression)
        guard range.location != NSNotFound else { return }
        editor.setSelectedRange(range)
        editor.scrollRangeToVisible(range)
    }
}

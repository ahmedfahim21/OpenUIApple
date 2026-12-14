import AppKit
import OpenUILang

private final class ChoiceButton: NSButton {
    var choose: () -> Void = {}
    @objc func invoke() { choose() }
}

/// A native card retained by AnswerView while unrelated parts of the answer stream.
final class AnswerPanelView: NSStackView {
    private var current: AnswerPanel?
    private var images: [String: NSImage] = [:]
    private var write: (PropValue) -> Void = { _ in }
    private var closed = Set<String>()

    init() {
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 13
        edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
    }
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 16, yRadius: 16).fill()
    }

    func update(_ panel: AnswerPanel, images: [String: NSImage], write: @escaping (PropValue) -> Void) {
        self.write = write
        let gallery = panel.kind == .gallery ? images : [:]
        guard current != panel || self.images != gallery else { return }
        if current?.rows != panel.rows { closed.removeAll() }
        current = panel
        self.images = gallery
        render(panel)
    }

    private func line(_ view: NSView) {
        addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo: widthAnchor, constant: -edgeInsets.left - edgeInsets.right).isActive = true
    }

    private func text(_ value: String, _ size: CGFloat = 14, _ color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: value)
        field.font = .systemFont(ofSize: size)
        field.textColor = color
        field.isSelectable = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.required, for: .vertical)
        return field
    }

    private func row(_ views: [NSView], equal: Bool = false) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 12
        if equal { stack.distribution = .fillEqually }
        return stack
    }

    private func button(_ title: String, symbol: String, active: Bool = false,
                        action: @escaping () -> Void) -> NSButton {
        let button = ChoiceButton()
        button.title = title
        button.bezelStyle = .push
        button.controlSize = .large
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.imagePosition = .imageLeading
        if active { button.bezelColor = .controlAccentColor }
        button.lineBreakMode = .byTruncatingTail
        button.toolTip = title
        button.setAccessibilityLabel(title)
        button.setAccessibilityValue(active ? 1 : 0)
        button.target = button
        button.action = #selector(ChoiceButton.invoke)
        button.choose = action
        return button
    }

    private func choice(_ name: String, key: String, symbol: String = "circle") -> NSButton {
        let active = current?.selection == key
        return button(name, symbol: active ? "checkmark.circle.fill" : symbol, active: active) { [weak self] in
            self?.write(.string(key))
        }
    }

    private func render(_ panel: AnswerPanel) {
        for view in arrangedSubviews { view.removeFromSuperview() }
        if panel.problem != nil {
            line(text("Waiting for valid " + panel.kind.rawValue + " data…", 13, .secondaryLabelColor))
            return
        }
        let selected = panel.selection
        if ![.citation, .symbol, .flashcard].contains(panel.kind) { line(text(panel.title, 19)) }
        switch panel.kind {
        case .symbol:
            let name = AnswerPanel.symbols[panel.rows[0][0]]
            let icon = NSImageView()
            icon.image = name.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
            icon.symbolConfiguration = .init(pointSize: 20, weight: .regular)
            icon.contentTintColor = panel.rows[0][0] == "warning" ? .systemOrange : .controlAccentColor
            icon.setAccessibilityElement(false)
            icon.widthAnchor.constraint(equalToConstant: 26).isActive = true
            line(row([icon, text(panel.title, 16)]))
        case .flashcard:
            let revealed = selected == "true"
            let content = panel.rows[0]
            line(text(revealed ? "Answer" : "Question", 13, .controlAccentColor))
            line(text(content[revealed ? 1 : 0], 28))
            if revealed { line(text(content[0], 14, .secondaryLabelColor)) }
            else if !content[2].isEmpty { line(text(content[2], 14, .secondaryLabelColor)) }
            let flip = button(revealed ? "Show question" : "Reveal answer", symbol: "arrow.triangle.2.circlepath") { [weak self] in
                self?.write(.bool(!revealed))
            }
            flip.bezelColor = revealed ? nil : .controlAccentColor
            flip.controlSize = .large
            addArrangedSubview(flip)
        case .citation:
            let open = selected == "true"
            let title = panel.title + "  ·  " + panel.rows[0][0]
            let toggle = button(title, symbol: open ? "chevron.down" : "chevron.right", active: open) { [weak self] in
                self?.write(.bool(!open))
            }
            toggle.alignment = .left
            toggle.isBordered = false
            toggle.contentTintColor = .controlAccentColor
            line(toggle)
            if open { line(text("“" + panel.rows[0][1] + "”", 16)) }
        case .tabs:
            segments(panel.rows.map { $0[0] }, panel)
            if let item = panel.rows.first(where: { $0[0] == selected }) { line(text(item[1], 15)) }
        case .comparison:
            segments(panel.options, panel)
            line(row([text("Feature", 13, .secondaryLabelColor)] + panel.options.map {
                text($0, 14, $0 == selected ? .controlAccentColor : .secondaryLabelColor)
            }, equal: true))
            for cells in panel.rows {
                let divider = NSBox()
                divider.boxType = .separator
                line(divider)
                line(row(cells.enumerated().map { index, value in
                    text(value, 14, index == 0 || panel.options[index - 1] == selected ? .labelColor : .secondaryLabelColor)
                }, equal: true))
            }
        case .accordion:
            for cells in panel.rows {
                let open = cells[0] == selected
                let toggle = button(cells[0], symbol: open ? "chevron.down" : "chevron.right", active: open) { [weak self] in
                    self?.write(.string(open ? "" : cells[0]))
                }
                toggle.isBordered = false
                toggle.contentTintColor = open ? .controlAccentColor : .labelColor
                toggle.alignment = .left
                line(toggle)
                if open { line(text(cells[1], 15, .secondaryLabelColor)) }
            }
        case .chips:
            for start in stride(from: 0, to: panel.options.count, by: 3) {
                line(row(panel.options.dropFirst(start).prefix(3).map { choice($0, key: $0) }, equal: true))
            }
        case .ranked, .timeline:
            for (index, item) in panel.rows.enumerated() {
                let ranked = panel.kind == .ranked
                let label = ranked ? "#\(index + 1)  " + item[0] : item[0]
                let pick = choice(label, key: item[0], symbol: ranked ? "circle" : "clock")
                let heading = text(ranked ? "Score  " + item[1] : item[1], 15,
                                   selected == item[0] ? .controlAccentColor : .labelColor)
                let detail = text(item[2], 13, .secondaryLabelColor)
                let stack = NSStackView(views: [heading, detail])
                stack.orientation = .vertical
                stack.alignment = .leading
                stack.spacing = 3
                detail.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
                line(row([pick, stack]))
                pick.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.29).isActive = true
            }
        case .gallery: gallery(panel)
        case .calendar: calendar(panel)
        case .tree: tree(panel)
        }
    }

    private func segments(_ labels: [String], _ panel: AnswerPanel) {
        let picker = NSSegmentedControl(labels: labels, trackingMode: .selectOne, target: self, action: #selector(selectSegment))
        picker.controlSize = .large
        picker.segmentDistribution = .fillEqually
        picker.selectedSegment = labels.firstIndex(of: panel.selection) ?? -1
        picker.setAccessibilityLabel(panel.title)
        for (index, label) in labels.enumerated() { picker.setToolTip(label, forSegment: index) }
        line(picker)
    }

    @objc private func selectSegment(_ sender: NSSegmentedControl) {
        guard sender.selectedSegment >= 0, let choice = sender.label(forSegment: sender.selectedSegment) else { return }
        write(.string(choice))
    }

    private func gallery(_ panel: AnswerPanel) {
        guard let selected = panel.rows.first(where: { $0[0] == panel.selection }) else { return }
        if let image = images[selected[0]] {
            let hero = NSImageView(image: image)
            hero.imageScaling = .scaleProportionallyUpOrDown
            hero.setAccessibilityLabel(selected[1])
            hero.heightAnchor.constraint(equalToConstant: 225).isActive = true
            line(hero)
        } else {
            line(text("Image unavailable · " + selected[0], 14, .secondaryLabelColor))
        }
        line(text(selected[1], 15))
        for start in stride(from: 0, to: panel.rows.count, by: 4) {
            let thumbs = panel.rows.dropFirst(start).prefix(4).map { item in
                let thumb = choice(item[0], key: item[0], symbol: "photo")
                if let image = images[item[0]] {
                    thumb.image = image
                    thumb.imageScaling = .scaleProportionallyUpOrDown
                    thumb.imagePosition = .imageOnly
                    thumb.isBordered = false
                    thumb.wantsLayer = true
                    thumb.layer?.cornerRadius = 8
                    thumb.layer?.borderColor = NSColor.controlAccentColor.cgColor
                    thumb.layer?.borderWidth = item[0] == panel.selection ? 2 : 0
                }
                thumb.setAccessibilityLabel(item[1])
                thumb.toolTip = item[1]
                thumb.heightAnchor.constraint(equalToConstant: 60).isActive = true
                return thumb
            }
            line(row(thumbs, equal: true))
        }
    }

    private func calendar(_ panel: AnswerPanel) {
        guard let date = CalendarDay.date(panel.selection) else { return }
        let picker = NSDatePicker()
        picker.datePickerStyle = .clockAndCalendar
        picker.datePickerElements = .yearMonthDay
        picker.calendar = CalendarDay.formatter.calendar
        picker.timeZone = CalendarDay.formatter.timeZone
        picker.dateValue = date
        picker.target = self
        picker.action = #selector(changeDate)
        picker.setAccessibilityLabel(panel.title)
        let agenda = NSStackView()
        agenda.orientation = .vertical
        agenda.alignment = .leading
        agenda.spacing = 10
        agenda.addArrangedSubview(text(panel.selection, 17))
        let events = panel.rows.filter { $0[0] == panel.selection }
        if events.isEmpty { agenda.addArrangedSubview(text("No events", 14, .secondaryLabelColor)) }
        for item in events {
            let event = text(item[1])
            agenda.addArrangedSubview(event)
            event.widthAnchor.constraint(equalTo: agenda.widthAnchor).isActive = true
        }
        line(row([picker, agenda]))
        let dates = Set(panel.rows.map { $0[0] }).sorted()
        for start in stride(from: 0, to: dates.count, by: 3) {
            line(row(dates.dropFirst(start).prefix(3).map { choice($0, key: $0, symbol: "calendar") }, equal: true))
        }
    }

    @objc private func changeDate(_ sender: NSDatePicker) {
        write(.string(CalendarDay.string(sender.dateValue)))
    }

    private func tree(_ panel: AnswerPanel) {
        func branches(_ rows: [[String]], prefix: String, depth: Int) {
            var seen = Set<String>()
            for item in rows {
                let tail = item[0].dropFirst(prefix.count)
                let name = String(tail.prefix { $0 != "/" })
                guard seen.insert(name).inserted else { continue }
                let folder = prefix + name + "/"
                let children = rows.filter { $0[0].hasPrefix(folder) }
                let node: NSButton
                if children.isEmpty {
                    node = choice(name, key: item[0], symbol: "doc")
                } else {
                    let open = !closed.contains(folder)
                    node = button(name, symbol: open ? "chevron.down" : "chevron.right") { [weak self] in
                        guard let self, let current else { return }
                        if open { closed.insert(folder) } else { closed.remove(folder) }
                        render(current)
                    }
                }
                node.isBordered = false
                node.contentTintColor = panel.selection == item[0] && children.isEmpty ? .controlAccentColor : .labelColor
                node.alignment = .left
                let inset = NSView()
                inset.widthAnchor.constraint(equalToConstant: CGFloat(depth) * 18).isActive = true
                line(row([inset, node]))
                if !children.isEmpty && !closed.contains(folder) { branches(children, prefix: folder, depth: depth + 1) }
            }
        }
        branches(panel.rows, prefix: "", depth: 0)
        if let leaf = panel.rows.first(where: { $0[0] == panel.selection }) { line(text(leaf[1], 15)) }
    }
}

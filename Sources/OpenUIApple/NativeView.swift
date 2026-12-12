import AppKit
import MapKit
import OpenUILang

private final class TopStack: NSStackView { override var isFlipped: Bool { true } }

@MainActor
public final class AnswerView: NSScrollView {
    let stack: NSStackView = TopStack()
    private var rows: [String: NativeRow] = [:]

    public init() {
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = true
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        documentView = stack
        NSLayoutConstraint.activate([
            stack.widthAnchor.constraint(equalTo: contentView.widthAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    /// Call after each change. Preserve the field editor and selection across chunks.
    public func display(_ document: AppleDocument) {
        var next: [String: NativeRow] = [:]
        for (i, block) in document.blocks.enumerated() {
            let key = block.id + "/" + block.type
            let row = rows[key] ?? NativeRow(block, document)
            next[key] = row
            if stack.arrangedSubviews.count <= i || stack.arrangedSubviews[i] !== row {
                row.removeFromSuperview()
                stack.insertArrangedSubview(row, at: i)
                row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -48).isActive = true
            }
            row.update(block)
        }
        for (key, row) in rows where next[key] == nil { row.removeFromSuperview() }
        rows = next
    }
}

@MainActor
public final class AnswerMap: MKMapView {
    private var current: [Pin] = []
    public func display(_ document: AppleDocument) { update(document.blocks.flatMap(\.pins)) }

    func update(_ pins: [Pin]) {
        guard current != pins else { return }
        current = pins
        removeAnnotations(annotations)
        let points = pins.map { pin in
            let point = MKPointAnnotation()
            point.title = pin.name
            point.coordinate = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)
            return point
        }
        addAnnotations(points)
        if let first = points.first, points.count == 1 {
            setRegion(MKCoordinateRegion(center: first.coordinate, latitudinalMeters: 1800, longitudinalMeters: 1800), animated: false)
        } else if !points.isEmpty { showAnnotations(points, animated: false) }
    }
}

private final class Grid: NSScrollView, NSTableViewDataSource, NSTableViewDelegate {
    let table = NSTableView()
    var data: [[String]] = []
    var headers: [String] = []
    func update(_ block: Block) {
        let labels = block["headers"].array.map(\.text)
        if labels != headers {
            headers = labels
            for column in table.tableColumns { table.removeTableColumn(column) }
            for (i, label) in labels.enumerated() {
                let column = NSTableColumn(identifier: .init(String(i)))
                column.title = label
                column.width = 150
                table.addTableColumn(column)
            }
        }
        let next = block["rows"].array.map { $0.array.map(\.text) }
        if next != data { data = next; table.reloadData() }
    }
    func numberOfRows(in tableView: NSTableView) -> Int { data.count }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let column = tableColumn, let i = Int(column.identifier.rawValue),
              data.indices.contains(row), data[row].indices.contains(i) else { return nil }
        return NSTextField(labelWithString: data[row][i])
    }
}

private final class NativeRow: NSStackView, NSTextFieldDelegate {
    private weak var model: AppleDocument?
    private var block: Block
    private let caption = NSTextField(wrappingLabelWithString: "")
    private var control: NSView?
    private var previousBars: [String] = []

    init(_ item: Block, _ model: AppleDocument) {
        self.block = item
        self.model = model
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 6
        caption.isSelectable = true
        caption.font = .systemFont(ofSize: item.type == "Heading" ? 25 : 14)
        switch item.type {
        case "Checkbox": control = NSButton(checkboxWithTitle: "", target: self, action: #selector(changed))
        case "Button": control = NSButton(title: "", target: self, action: #selector(changed))
        case "Input":
            let input = NSTextField()
            input.delegate = self
            addArrangedSubview(caption)
            control = input
        case "Select":
            let menu = NSPopUpButton()
            menu.target = self
            menu.action = #selector(changed)
            addArrangedSubview(caption)
            control = menu
        case "Progress":
            let bar = NSProgressIndicator()
            bar.isIndeterminate = false
            addArrangedSubview(caption)
            control = bar
        case "Table":
            let grid = Grid()
            grid.hasVerticalScroller = true
            grid.hasHorizontalScroller = true
            grid.table.delegate = grid
            grid.table.dataSource = grid
            grid.table.usesAlternatingRowBackgroundColors = true
            grid.documentView = grid.table
            grid.heightAnchor.constraint(equalToConstant: 160).isActive = true
            control = grid
        case "Map":
            let map = AnswerMap()
            map.heightAnchor.constraint(equalToConstant: 240).isActive = true
            control = map
        case "BarChart": break
        default: control = caption
        }
        if let control {
            addArrangedSubview(control)
            if !(control is NSButton) || control is NSPopUpButton {
                control.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
            }
        }
    }
    required init?(coder: NSCoder) { nil }

    func update(_ item: Block) {
        block = item
        switch control {
        case let menu as NSPopUpButton:
            caption.stringValue = item.label
            if menu.itemTitles != item.options {
                menu.removeAllItems()
                menu.addItems(withTitles: item.options)
            }
            menu.selectItem(withTitle: item.value.text)
            menu.isEnabled = !item.options.isEmpty
            menu.setAccessibilityLabel(item.label)
        case let button as NSButton:
            button.title = item.label
            button.isEnabled = item.type == "Checkbox" || item.action != nil
            if item.type == "Checkbox" { button.state = item.value == .bool(true) ? .on : .off }
        case let field as NSTextField where item.type == "Input":
            caption.stringValue = item.label
            field.setAccessibilityLabel(item.label)
            if field.stringValue != item.value.text { field.stringValue = item.value.text }
        case let bar as NSProgressIndicator:
            bar.doubleValue = item.value.number ?? 0
            caption.stringValue = "Progress    \(item.value.text)%"
        case let map as AnswerMap: map.update(item.pins)
        case let grid as Grid: grid.update(item)
        default:
            if item.type == "BarChart" {
                guard previousBars != item.lines else { return }
                previousBars = item.lines
                for child in arrangedSubviews { child.removeFromSuperview() }
                let values = item["values"].array.map { $0.number ?? 0 }
                for (label, value) in zip(item.lines, values) {
                    addArrangedSubview(NSTextField(labelWithString: label))
                    let bar = NSProgressIndicator()
                    bar.isIndeterminate = false
                    bar.maxValue = max(1, values.max() ?? 1)
                    bar.doubleValue = value
                    addArrangedSubview(bar)
                    bar.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
                }
            } else { caption.stringValue = item.lines.joined(separator: "\n") }
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        if let field = control as? NSTextField { model?.edit(block.field, .string(field.stringValue)) }
    }

    @objc private func changed() {
        if let menu = control as? NSPopUpButton, let selected = menu.titleOfSelectedItem {
            model?.edit(block.field, .string(selected))
        } else if block.type == "Checkbox", let button = control as? NSButton {
            model?.edit(block.field, .bool(button.state == .on))
        } else if let plan = block.action { model?.perform(plan) }
    }
}

import AppKit
import MapKit
import OpenUILang

private final class TopStack: NSStackView { override var isFlipped: Bool { true } }

/// A scrollable AppKit view that reconciles streamed components in place.
///
/// Call ``display(_:)`` in ``AppleDocument/onChange``. The view preserves controls as later statements arrive.
///
/// ![Trip checklist with editable checkboxes and progress.](example-2.png)
@MainActor
public final class AnswerView: NSScrollView {
    let stack: NSStackView = TopStack()
    private var rows: [String: NSView] = [:]
    private weak var owner: AppleDocument?

    /// Creates an empty view ready to install in a window or view controller.
    public init() {
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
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
        if owner !== document {
            rows.values.forEach { $0.removeFromSuperview() }
            rows.removeAll()
            owner = document
        }
        var next: [String: NSView] = [:]
        func mount(_ nodes: [Layout], in parent: NSStackView) {
            for (i, node) in nodes.enumerated() {
                let row: NSView
                switch node {
                case .leaf(let block):
                    if let component = block.custom {
                        let native = rows[node.key] ?? component.make()
                        component.apply(native)
                        row = native
                    } else {
                        let native = rows[node.key] as? NativeRow ?? NativeRow(block, document)
                        native.update(block)
                        row = native
                    }
                case .group(_, let type, let children):
                    let group = rows[node.key] as? NSStackView ?? NSStackView()
                    group.orientation = type == "Row" ? .horizontal : .vertical
                    group.distribution = type == "Row" ? .fillEqually : .fill
                    group.alignment = type == "Row" ? .top : .leading
                    group.spacing = 12
                    if type == "Card" || type == "Form" {
                        group.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
                        group.wantsLayer = true
                        group.layer?.cornerRadius = 14
                        group.layer?.backgroundColor = NSColor.systemIndigo.withAlphaComponent(0.08).cgColor
                    }
                    mount(children, in: group)
                    row = group
                }
                next[node.key] = row
                if parent.arrangedSubviews.count <= i || parent.arrangedSubviews[i] !== row {
                    row.removeFromSuperview()
                    parent.insertArrangedSubview(row, at: i)
                    if parent.orientation == .vertical {
                        let inset = parent.edgeInsets.left + parent.edgeInsets.right
                        row.widthAnchor.constraint(equalTo: parent.widthAnchor, constant: -inset).isActive = true
                    }
                }
            }
        }
        mount(document.layout, in: stack)
        for (key, row) in rows where next[key] == nil { row.removeFromSuperview() }
        rows = next
    }
}

/// A MapKit view showing all valid pins in an answer.
///
/// Use an embedded map inside ``AnswerView`` or keep this view as a separate destination. Check ``AppleDocument/hasMap`` before presenting a map tab.
///
/// ```swift
/// let map = AnswerMap()
/// document.push(#"root = Map([["Gion", 35.0037, 135.7788]])"#)
/// document.finish()
/// map.display(document)
/// ```
///
/// Map tiles need a network connection.
@MainActor
public final class AnswerMap: MKMapView, MKMapViewDelegate {
    private var routes: [[Pin]] = []

    /// Draws ordered route stops as a line, without requesting driving directions.
    public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: line)
        renderer.strokeColor = .systemIndigo
        renderer.lineWidth = 4
        return renderer
    }

    private var current: [Pin] = []
    /// Frames new locations and preserves the camera when the pins stay unchanged.
    public func display(_ document: AppleDocument) { update(document.blocks) }

    func update(_ blocks: [Block]) {
        let pins = blocks.flatMap(\.pins)
        let paths = blocks.filter { $0.type == "Route" }.map(\.pins)
        guard current != pins || paths != routes else { return }
        delegate = self
        removeOverlays(overlays)
        routes = paths
        for path in paths where path.count > 1 {
            let coordinates = path.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            addOverlay(MKPolyline(coordinates: coordinates, count: coordinates.count))
        }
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

final class Grid: NSScrollView, NSTableViewDataSource, NSTableViewDelegate {
    let table = NSTableView()
    private var source: [[String]] = []
    private(set) var data: [[String]] = []
    let search = NSSearchField()

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refresh()
    }

    @objc func refresh() {
        let query = search.stringValue
        let filtered = source.filter { row in query.isEmpty || row.contains { $0.localizedCaseInsensitiveContains(query) } }
        guard let descriptor = table.sortDescriptors.first, let key = descriptor.key, let column = Int(key) else {
            data = filtered
            table.reloadData()
            return
        }
        data = filtered.sorted { lhs, rhs in
            guard lhs.indices.contains(column), rhs.indices.contains(column) else {
                return lhs.indices.contains(column)
            }
            let a = lhs[column], b = rhs[column]
            if let x = Double(a), let y = Double(b), x.isFinite, y.isFinite {
                return descriptor.ascending ? x < y : x > y
            }
            return a.localizedStandardCompare(b) == (descriptor.ascending ? .orderedAscending : .orderedDescending)
        }
        table.reloadData()
    }
    var headers: [String] = []
    func update(_ block: Block) {
        let labels = block["headers"].array.map(\.text)
        if labels != headers {
            headers = labels
            table.sortDescriptors = []
            for column in table.tableColumns { table.removeTableColumn(column) }
            for (i, label) in labels.enumerated() {
                let column = NSTableColumn(identifier: .init(String(i)))
                column.title = label
                column.width = 150
                column.sortDescriptorPrototype = NSSortDescriptor(key: String(i), ascending: true)
                table.addTableColumn(column)
            }
        }
        let next = block["rows"].array.map { $0.array.map(\.text) }
        if next != source { source = next; refresh() }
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
        case "Toggle", "Slider", "Stepper", "Segmented":
            addArrangedSubview(caption)
            let field: NSControl
            switch item.type {
            case "Toggle": field = NSSwitch()
            case "Slider": field = NSSlider()
            case "Stepper": field = NSStepper()
            default: field = NSSegmentedControl()
            }
            field.target = self
            field.action = #selector(changed)
            control = field
        case "Divider":
            let line = NSBox()
            line.boxType = .separator
            control = line
        case "Metric":
            addArrangedSubview(caption)
            let value = NSTextField(labelWithString: "")
            value.font = .monospacedDigitSystemFont(ofSize: 26, weight: .regular)
            control = value
        case "Badge":
            caption.textColor = .systemIndigo
            caption.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            control = caption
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
            grid.search.placeholderString = "Filter rows"
            grid.search.target = grid
            grid.search.action = #selector(Grid.refresh)
            grid.search.sendsSearchStringImmediately = true
            addArrangedSubview(grid.search)
            grid.search.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
            grid.hasVerticalScroller = true
            grid.hasHorizontalScroller = true
            grid.table.delegate = grid
            grid.table.dataSource = grid
            grid.table.usesAlternatingRowBackgroundColors = true
            grid.documentView = grid.table
            grid.heightAnchor.constraint(equalToConstant: 160).isActive = true
            control = grid
        case "Map", "Route":
            let map = AnswerMap()
            map.heightAnchor.constraint(equalToConstant: 240).isActive = true
            control = map
        case "Gauge", "Sparkline":
            addArrangedSubview(caption)
            let chart = Plot()
            chart.heightAnchor.constraint(equalToConstant: 100).isActive = true
            control = chart
        case "BarChart": break
        default: control = caption
        }
        if let control {
            addArrangedSubview(control)
            if (!(control is NSButton) || control is NSPopUpButton) && !(control is NSSwitch) && !(control is NSStepper) {
                control.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
            }
        }
    }
    required init?(coder: NSCoder) { nil }

    func update(_ item: Block) {
        block = item
        (control as? NSControl)?.setAccessibilityLabel(item.label.isEmpty ? nil : item.label)
        switch control {
        case let chart as Plot:
            caption.stringValue = item.label
            chart.update(item)
        case let toggle as NSSwitch:
            caption.stringValue = item.label
            toggle.state = item.value == .bool(true) ? .on : .off
        case let segmented as NSSegmentedControl:
            caption.stringValue = item.label
            segmented.segmentCount = item.options.count
            for (i, option) in item.options.enumerated() { segmented.setLabel(option, forSegment: i) }
            segmented.selectedSegment = item.options.firstIndex(of: item.value.text) ?? -1
            segmented.isEnabled = !item.options.isEmpty
        case let number as NSControl where item.type == "Slider" || item.type == "Stepper":
            guard let range = item.bounds, let value = item.value.number, range.contains(value) else { number.isEnabled = false; break }
            caption.stringValue = item.label + "    " + value.formatted(.number.precision(.fractionLength(0...2)))
            if let slider = number as? NSSlider { slider.minValue = range.lowerBound; slider.maxValue = range.upperBound }
            if let stepper = number as? NSStepper { stepper.minValue = range.lowerBound; stepper.maxValue = range.upperBound }
            number.doubleValue = value
            number.isEnabled = true
        case let value as NSTextField where item.type == "Metric":
            caption.stringValue = item.label
            caption.textColor = .secondaryLabelColor
            value.stringValue = item.value.text
        case is NSBox: break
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
            let needsHost = item.action?.steps.contains { step in
                switch step { case .openURL, .continueConversation: return true; default: return false }
            } == true
            button.isEnabled = item.type == "Checkbox" || (item.action != nil && (!needsHost || model?.hostReady == true))
            if item.type == "Checkbox" { button.state = item.value == .bool(true) ? .on : .off }
        case let field as NSTextField where item.type == "Input":
            caption.stringValue = item.label
            if let problem = item.validation {
                caption.stringValue += "   ·   " + problem
                caption.textColor = .systemRed
            } else { caption.textColor = .labelColor }
            field.setAccessibilityLabel(caption.stringValue)
            if field.stringValue != item.value.text { field.stringValue = item.value.text }
        case let bar as NSProgressIndicator:
            bar.doubleValue = item.value.number ?? 0
            caption.stringValue = "Progress    \(item.value.text)%"
        case let map as AnswerMap: map.update([item])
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
        if let toggle = control as? NSSwitch {
            model?.edit(block.field, .bool(toggle.state == .on))
        } else if let segments = control as? NSSegmentedControl, block.options.indices.contains(segments.selectedSegment) {
            model?.edit(block.field, .string(block.options[segments.selectedSegment]))
        } else if let number = control as? NSControl, block.type == "Slider" || block.type == "Stepper" {
            model?.edit(block.field, .number(number.doubleValue))
        } else if let menu = control as? NSPopUpButton, let selected = menu.titleOfSelectedItem {
            model?.edit(block.field, .string(selected))
        } else if block.type == "Checkbox", let button = control as? NSButton {
            model?.edit(block.field, .bool(button.state == .on))
        } else if let plan = block.action { model?.perform(plan) }
    }
}

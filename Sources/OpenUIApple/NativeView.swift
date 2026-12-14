import AppKit
import MapKit
import OpenUILang

private final class Surface: NSStackView {
    /// Draws hairlines between rows, as a grouped macOS form does.
    var separators = false {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.controlBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).fill()
        guard separators else { return }
        NSColor.separatorColor.setFill()
        let rows = arrangedSubviews.filter { !$0.isHidden }
        for row in rows.dropLast() {
            NSRect(x: edgeInsets.left, y: row.frame.minY - spacing / 2 - 0.25, width: bounds.width - edgeInsets.left - edgeInsets.right, height: 0.5).fill()
        }
    }

    override func layout() {
        super.layout()
        if separators { needsDisplay = true }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class TopStack: NSStackView { override var isFlipped: Bool { true } }

/// A scrollable AppKit view that reconciles streamed components in place.
///
/// Call ``display(_:)`` in ``AppleDocument/onChange``. The view preserves controls as later statements arrive.
///
/// Each leaf view's `identifier` is its node identifier from ``AppleDocument/nodes``, such as `root.0:email`,
/// so UI tests can find a control by the statement that created it.
///
/// See <doc:Examples> for a travel budget with bound controls and a live total.
@MainActor
public final class AnswerView: NSScrollView {
    let stack: NSStackView = TopStack()
    private var rows: [String: NSView] = [:]
    private weak var owner: AppleDocument?

    /// Images available to ImageGallery, keyed by identifiers your app supplies to the model.
    ///
    /// Assign before displaying the answer. Unknown identifiers show an unavailable label.
    /// No files or URLs are opened by the renderer.
    public var galleryImages: [String: NSImage] = [:] {
        didSet { if let owner { display(owner) } }
    }

    /// Override a leaf’s appearance by statement and component name. Return nil to inherit the window.
    /// Reusing a control preserves its editor and focus when the appearance changes.
    public var componentAppearance: ((_ statement: String, _ component: String) -> NSAppearance?)? {
        didSet { if let owner { display(owner) } }
    }

    /// Creates an empty view ready to install in a window or view controller.
    ///
    /// Install the view as a controller’s root view or constrain its edges to a container. It supplies its own vertical scrolling.
    ///
    /// ```swift
    /// let answer = AnswerView()
    /// controller.view = answer
    /// answer.display(document)
    /// ```
    ///
    /// Keep the document alive in the controller. Connect ``AppleDocument/onChange`` before pushing text so later chunks refresh this view.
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

    /// Read-only diagnostics for the bundled developer tools. No view or action escapes.
    package struct Inspection {
        package let statement: String
        package let component: String
        package let nativeClass: String
        package let field: String?
        package let value: String?
        package let properties: [String]
        package let partial: Bool
        package let validation: String?
    }

    package var inspectableRows: [(key: String, title: String)] {
        guard let owner else { return [] }
        return owner.blocks.map { block in
            let label = block.label.isEmpty ? block.statement : block.label
            let title = label == block.type ? block.id : String(label.prefix(48))
            return (Layout.leaf(block).key, "\(block.type) · \(title)")
        }
    }

    package func inspectionKey(for descendant: NSView) -> String? {
        var current: NSView? = descendant
        while let view = current, view !== self {
            if let key = rows.first(where: { $0.value === view })?.key {
                return owner?.blocks.contains { Layout.leaf($0).key == key } == true ? key : nil
            }
            current = view.superview
        }
        return nil
    }

    package func inspect(_ key: String, reveal: Bool = false) -> Inspection? {
        guard let row = rows[key], let block = owner?.blocks.first(where: { Layout.leaf($0).key == key }) else { return nil }
        if reveal { row.scrollToVisible(row.bounds) }
        let native = (row as? NativeRow)?.inspectedControl ?? row
        let props = block.props.entries.filter { $0.key != "value" }.map {
            "\($0.key) = \($0.value.description)"
        }.sorted()
        return Inspection(statement: block.statement, component: block.type,
                          nativeClass: String(describing: type(of: native)),
                          field: block.bound || block["value"] != .null ? block.field : nil,
                          value: block.value == .null ? nil : block.value.description,
                          properties: props, partial: block.partial,
                          validation: block.validation ?? AnswerPanel(block)?.problem)
    }


    /// Call after each change. Preserve the field editor and selection across chunks.
    ///
    /// Reuse a single view for the answer. Replacing it on every chunk discards selection and keyboard focus.
    ///
    /// ```swift
    /// document.onChange = { [weak document, weak answer] in
    ///     if let document { answer?.display(document) }
    /// }
    /// ```
    ///
    /// If you connect after a response has already started, call this method once immediately to display the current state.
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
                    if let panel = AnswerPanel(block) {
                        let native = rows[node.key] as? AnswerPanelView ?? AnswerPanelView()
                        native.update(panel, images: galleryImages) { [weak document] value in
                            document?.edit(block.field, value)
                        }
                        row = native
                    } else if let component = block.custom {
                        let native = rows[node.key] ?? component.make()
                        component.apply(native)
                        row = native
                    } else {
                        let grouped = NativeRow.groups(block.type, inForm: (parent as? Surface)?.separators == true)
                        let reused = (rows[node.key] as? NativeRow).flatMap { $0.grouped == grouped ? $0 : nil }
                        let native = reused ?? NativeRow(block, document, grouped: grouped)
                        native.update(block)
                        row = native
                    }
                    let override = componentAppearance?(block.statement, block.type)
                    if row.appearance !== override { row.appearance = override }
                case .group(_, let type, let children, let spacing):
                    let group = rows[node.key] as? NSStackView ?? (type == "Card" || type == "Form" ? Surface() : NSStackView())
                    let horizontal = type == "Row" || type == "ButtonRow"
                    group.orientation = horizontal ? .horizontal : .vertical
                    group.distribution = type == "Row" ? .fillEqually : (type == "ButtonRow" ? .gravityAreas : .fill)
                    group.alignment = horizontal ? .centerY : .leading
                    group.spacing = spacing
                    if type == "Card" {
                        group.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
                    } else if type == "Form", let surface = group as? Surface {
                        surface.separators = true
                        group.spacing = 1
                        group.edgeInsets = NSEdgeInsets(top: 4, left: 18, bottom: 4, right: 18)
                    }
                    mount(children, in: group)
                    row = group
                }
                if let previous = rows[node.key], previous !== row { previous.removeFromSuperview() }
                next[node.key] = row
                if case .leaf(let block) = node { row.identifier = NSUserInterfaceItemIdentifier(block.id) }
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
    /// Whether MapKit finished drawing the current viewport with all tiles available.
    public private(set) var isFullyRendered = false

    /// Invalidate the previous frame when MapKit starts drawing a new one.
    public func mapViewWillStartRenderingMap(_ mapView: MKMapView) { isFullyRendered = false }

    /// Track incomplete frames so a host can wait before capturing the window.
    public func mapViewDidFinishRenderingMap(_ mapView: MKMapView, fullyRendered: Bool) {
        isFullyRendered = fullyRendered
    }
    private var routes: [[Pin]] = []
    private var areas: [Double] = []

    /// Draws routes and areas.
    ///
    /// MapKit invokes this delegate method for each overlay. A Route with a `path`, such as the one the `directions` tool from ``AppleTool/maps()`` returns, follows that path. A Route without one connects its stops with straight lines that can cross water or buildings. An Area draws a shaded circle.
    public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let circle = overlay as? MKCircle {
            let renderer = MKCircleRenderer(circle: circle)
            renderer.fillColor = NSColor.systemIndigo.withAlphaComponent(0.14)
            renderer.strokeColor = NSColor.systemIndigo.withAlphaComponent(0.7)
            renderer.lineWidth = 2
            return renderer
        }
        guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
        let renderer = MKPolylineRenderer(polyline: line)
        renderer.strokeColor = .systemIndigo
        renderer.lineWidth = 4
        return renderer
    }

    private var current: [Pin] = []
    /// Frames new locations and preserves the camera when the pins stay unchanged.
    ///
    /// Call this from the same change handler that refreshes your ``AnswerView``. A later chunk can add stops to a route, while an unrelated text change leaves the current zoom intact.
    ///
    /// ```swift
    /// answer.display(document)
    /// map.display(document)
    /// map.isHidden = !document.hasMap
    /// ```
    ///
    /// Passing a reset document removes the previous annotations and route lines.
    public func display(_ document: AppleDocument) { update(document.blocks) }

    func update(_ blocks: [Block]) {
        let pins = blocks.flatMap(\.pins)
        let paths = blocks.filter { $0.type == "Route" }.map { $0.path.isEmpty ? $0.pins : $0.path }
        let circles = blocks.filter { $0.type == "Area" }.compactMap { block in block.pins.first.map { ($0, block["meters"].number ?? 0) } }
        guard current != pins || paths != routes || circles.map(\.1) != areas else { return }
        isFullyRendered = false
        delegate = self
        removeOverlays(overlays)
        routes = paths
        areas = circles.map(\.1)
        for path in paths where path.count > 1 {
            let coordinates = path.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            addOverlay(MKPolyline(coordinates: coordinates, count: coordinates.count))
        }
        for (center, meters) in circles {
            addOverlay(MKCircle(center: CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude), radius: meters))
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
        if let widest = circles.max(by: { $0.1 < $1.1 }), points.count == circles.count {
            setRegion(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: widest.0.latitude, longitude: widest.0.longitude),
                                         latitudinalMeters: widest.1 * 2.6, longitudinalMeters: widest.1 * 2.6), animated: false)
        } else if let first = points.first, points.count == 1 {
            setRegion(MKCoordinateRegion(center: first.coordinate, latitudinalMeters: 1800, longitudinalMeters: 1800), animated: false)
        } else if !points.isEmpty { showAnnotations(points, animated: false) }
    }
}

final class Grid: NSScrollView, NSTableViewDataSource, NSTableViewDelegate {
    let table = NSTableView()
    // NSTableView requests visible cells. Keep source rows unformatted until a cell,
    // filter or sort asks for one. A nil permutation is the entire original order.
    private var source: [PropValue] = []
    private var order: [Int]?
    private var rowCount: Int { order?.count ?? source.count }
    private func values(at index: Int) -> [PropValue] { source[order?[index] ?? index].array }
    var data: [[String]] { (0..<rowCount).map { values(at: $0).map(\.text) } }
    let search = NSSearchField()

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refresh()
    }

    @objc func refresh() {
        let query = search.stringValue
        order = query.isEmpty ? nil : source.indices.filter { index in
            source[index].array.contains { $0.text.localizedCaseInsensitiveContains(query) }
        }
        if let descriptor = table.sortDescriptors.first, let key = descriptor.key, let column = Int(key) {
            // Compute only the requested sort column once, including for multi-thousand-row tables.
            let keys = source.map { row -> String in
                let cells = row.array
                return cells.indices.contains(column) ? cells[column].text : ""
            }
            order = (order ?? Array(source.indices)).sorted { lhs, rhs in
                let a = keys[lhs], b = keys[rhs]
                if let x = Double(a), let y = Double(b), x.isFinite, y.isFinite {
                    return descriptor.ascending ? x < y : x > y
                }
                return a.localizedStandardCompare(b) == (descriptor.ascending ? .orderedAscending : .orderedDescending)
            }
        }
        table.reloadData()
    }
    var headers: [String] = []
    /// Columns whose sampled rows hold only numbers or amounts, aligned on the trailing edge.
    private var numeric: [Bool] = []
    var fittedHeight: NSLayoutConstraint?
    // Legacy scrollbars consume space inside the viewport. AppKit can tile
    // again after resizing columns or switching the system scrollbar style.
    override func tile() {
        super.tile()
        fitRows()
    }

    private func fitRows() {
        guard let fittedHeight else { return }
        let header = max(table.headerView?.frame.height ?? 0, 32)
        let rows = CGFloat(source.count) * (table.rowHeight + table.intercellSpacing.height)
        let scrollbar: CGFloat
        if scrollerStyle == .legacy, let bar = horizontalScroller, !bar.isHidden {
            scrollbar = bar.frame.height
        } else {
            scrollbar = 0
        }
        let height = min(rows + header + 6 + scrollbar, 320)
        if fittedHeight.constant != height { fittedHeight.constant = height }
    }

    static let amount = #/[-+]?[$€£¥₹]?\s?[-+]?[\d,]+(\.\d+)?\s?%?/#

    func update(_ block: Block) {
        let labels = block["headers"].array.map(\.text)
        let changed = labels != headers
        if changed {
            headers = labels
            table.sortDescriptors = []
            for column in table.tableColumns { table.removeTableColumn(column) }
            for (i, label) in labels.enumerated() {
                let column = NSTableColumn(identifier: .init(String(i)))
                column.title = label
                // Start compact enough for a side-by-side PDF. Leave wider tables scrollable.
                let font = NSFont.systemFont(ofSize: 13)
                let samples = block["rows"].array.prefix(32).compactMap { row in
                    row.array.indices.contains(i) ? row.array[i].text : nil
                }
                let measured = ([label] + samples).map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
                column.width = min(220, max(68, ceil(measured) + 22))
                column.sortDescriptorPrototype = NSSortDescriptor(key: String(i), ascending: true)
                table.addTableColumn(column)
            }
        }
        let next = block["rows"].array
        if changed || next != source {
            source = next
            numeric = labels.indices.map { c in
                let values = next.prefix(32).compactMap { $0.array.indices.contains(c) ? $0.array[c].text : nil }.filter { !$0.isEmpty }
                return !values.isEmpty && values.allSatisfy { $0.wholeMatch(of: Self.amount) != nil }
            }
            for (i, column) in table.tableColumns.enumerated() where numeric.indices.contains(i) {
                column.headerCell.alignment = numeric[i] ? .right : .natural
            }
            if next.count <= 6 { search.stringValue = "" }
            search.isHidden = next.count <= 6
            fitRows()
            refresh()
        }
    }
    func numberOfRows(in tableView: NSTableView) -> Int { rowCount }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let column = tableColumn, let i = Int(column.identifier.rawValue),
              (0..<rowCount).contains(row), values(at: row).indices.contains(i) else { return nil }
        let text = values(at: row)[i].text
        let identifier = NSUserInterfaceItemIdentifier("GridCell")
        let trailing = numeric.indices.contains(i) && numeric[i]
        if let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView {
            cell.textField?.stringValue = text
            cell.textField?.alignment = trailing ? .right : .natural
            cell.textField?.font = trailing ? .monospacedDigitSystemFont(ofSize: 13, weight: .regular) : .systemFont(ofSize: 13)
            return cell
        }
        let cell = NSTableCellView()
        cell.identifier = identifier
        let label = NSTextField(labelWithString: text)
        label.alignment = trailing ? .right : .natural
        label.font = trailing ? .monospacedDigitSystemFont(ofSize: 13, weight: .regular) : .systemFont(ofSize: 13)
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(label)
        cell.textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }
}

/// Calendar days travel as `YYYY-MM-DD` strings in a fixed Gregorian calendar, independent of the Mac's locale and time zone.
enum CalendarDay {
    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        return formatter
    }()

    static func date(_ text: String) -> Date? {
        guard text.wholeMatch(of: #/\d{4}-\d{2}-\d{2}/#) != nil, let date = formatter.date(from: text),
              formatter.string(from: date) == text else { return nil }
        return date
    }

    static func string(_ date: Date) -> String { formatter.string(from: date) }
}

private final class NativeRow: NSStackView, NSTextFieldDelegate, NSTextViewDelegate {
    private weak var model: AppleDocument?
    private var block: Block
    /// Laid out as one row of a grouped form: label on the leading edge, control on the trailing edge.
    let grouped: Bool
    private let caption = NSTextField(wrappingLabelWithString: "")
    private var stepperValue: NSTextField?
    private var control: NSView?
    fileprivate var inspectedControl: NSView { textView ?? control ?? caption }
    /// A view placed below the control, such as the Clear button under a signature pad.
    private var extra: NSView?
    private var textView: NSTextView?
    private static let fields: Set<String> = ["Input", "Select", "Segmented", "Radio", "Checkbox", "Toggle", "Slider", "Stepper", "DatePicker", "Metric"]

    static func groups(_ type: String, inForm: Bool) -> Bool { inForm && fields.contains(type) }

    init(_ item: Block, _ model: AppleDocument, grouped inForm: Bool) {
        self.block = item
        self.model = model
        grouped = Self.groups(item.type, inForm: inForm)
        super.init(frame: .zero)
        orientation = grouped ? .horizontal : .vertical
        alignment = grouped ? .centerY : .leading
        spacing = grouped ? 16 : 6
        if grouped { edgeInsets = NSEdgeInsets(top: 9, left: 0, bottom: 9, right: 0) }
        caption.isSelectable = true
        caption.font = .systemFont(ofSize: item.type == "Heading" ? 25 : (grouped ? 13 : 14))
        switch item.type {
        case "Diagram":
            let drawing = DiagramView()
            drawing.heightAnchor.constraint(equalTo: drawing.widthAnchor, multiplier: 0.4).isActive = true
            control = drawing
        case "SoundHeader": control = SoundHeader()
        case "Checkbox":
            if grouped { addArrangedSubview(caption) }
            control = NSButton(checkboxWithTitle: "", target: self, action: #selector(changed))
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
        case "DatePicker":
            addArrangedSubview(caption)
            let picker = NSDatePicker()
            picker.datePickerStyle = .textFieldAndStepper
            picker.datePickerElements = .yearMonthDay
            picker.calendar = CalendarDay.formatter.calendar
            picker.timeZone = CalendarDay.formatter.timeZone
            picker.isBezeled = true
            picker.target = self
            picker.action = #selector(changed)
            control = picker
        case "Radio":
            addArrangedSubview(caption)
            let group = RadioGroup()
            group.onSelect = { [weak self] option in
                guard let self else { return }
                self.model?.edit(self.block.field, .string(option))
            }
            control = group
        case "TextArea":
            addArrangedSubview(caption)
            let scroll = NSScrollView()
            let text = NSTextView()
            text.isRichText = false
            text.font = .systemFont(ofSize: 13)
            text.textContainerInset = NSSize(width: 4, height: 6)
            text.delegate = self
            text.isVerticallyResizable = true
            text.autoresizingMask = .width
            scroll.documentView = text
            scroll.hasVerticalScroller = true
            scroll.borderType = .bezelBorder
            scroll.heightAnchor.constraint(equalToConstant: 88).isActive = true
            textView = text
            control = scroll
        case "Signature":
            addArrangedSubview(caption)
            let pad = SignaturePad()
            pad.heightAnchor.constraint(equalToConstant: 110).isActive = true
            pad.onChange = { [weak self] strokes in
                guard let self else { return }
                self.model?.edit(self.block.field, Strokes.value(strokes))
            }
            extra = NSButton(title: "Clear signature", target: self, action: #selector(clearSignature))
            control = pad
        case "Highlight": control = QuoteView()
        case "Stamp": control = StampView()
        case "Watermark":
            caption.font = .systemFont(ofSize: 34)
            caption.textColor = .tertiaryLabelColor
            control = caption
        case "LookAround":
            let look = LookAroundHost()
            look.heightAnchor.constraint(equalToConstant: 220).isActive = true
            control = look
        case "Divider", "PageBreak":
            let line = NSBox()
            line.boxType = .separator
            control = line
        case "Metric":
            addArrangedSubview(caption)
            let value: NSTextField
            if grouped {
                value = NSTextField(labelWithString: "")
                value.alignment = .right
            } else {
                // A long value wraps inside its card instead of running past the edge.
                value = NSTextField(wrappingLabelWithString: "")
                value.maximumNumberOfLines = 3
                value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            }
            value.font = .monospacedDigitSystemFont(ofSize: grouped ? 15 : 31, weight: .regular)
            control = value
        case "Badge":
            caption.textColor = .systemIndigo
            caption.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            control = caption
        case "Input":
            let input = NSTextField()
            input.delegate = self
            input.bezelStyle = .roundedBezel
            input.lineBreakMode = .byTruncatingTail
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
            grid.search.setAccessibilityLabel("Filter rows")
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
            grid.table.rowHeight = 28
            grid.table.intercellSpacing = NSSize(width: 6, height: grid.table.intercellSpacing.height)
            grid.autohidesScrollers = true
            grid.documentView = grid.table
            grid.fittedHeight = grid.heightAnchor.constraint(equalToConstant: 160)
            grid.fittedHeight?.isActive = true
            grid.table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
            control = grid
        case "Map", "Route", "Area":
            let map = AnswerMap()
            map.heightAnchor.constraint(equalToConstant: 240).isActive = true
            control = map
        case "Gauge", "Sparkline":
            addArrangedSubview(caption)
            let chart = Plot()
            chart.heightAnchor.constraint(equalToConstant: item.type == "Gauge" ? 108 : 164).isActive = true
            control = chart
        case _ where ChartData.types.contains(item.type):
            control = ChartHost(rootView: AnswerChart(data: ChartData(item)))
        default: control = caption
        }
        if grouped {
            layOutGrouped()
        } else if let stepper = control as? NSStepper {
            addArrangedSubview(pair(stepper, size: 31))
        } else if let control {
            addArrangedSubview(control)
            if (!(control is NSButton) || control is NSPopUpButton) && !(control is NSSwitch) && !(control is NSDatePicker)
                && !(control is StampView) && !(control is RadioGroup) {
                control.widthAnchor.constraint(equalTo: widthAnchor).isActive = true
            }
            if let extra { addArrangedSubview(extra) }
        }
    }
    required init?(coder: NSCoder) { nil }

    private func pair(_ stepper: NSStepper, size: CGFloat) -> NSStackView {
        let number = NSTextField(labelWithString: "")
        number.font = .monospacedDigitSystemFont(ofSize: size, weight: .regular)
        let pair = NSStackView(views: [number, stepper])
        pair.orientation = .horizontal
        pair.alignment = .centerY
        pair.spacing = 8
        stepperValue = number
        return pair
    }

    /// Label on the leading edge, control on the trailing edge, like a row in System Settings.
    private func layOutGrouped() {
        guard let control else { return }
        caption.setContentHuggingPriority(.defaultLow, for: .horizontal)
        caption.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        caption.maximumNumberOfLines = 2
        let trailing: NSView = (control as? NSStepper).map { pair($0, size: 15) } ?? control
        let spacer = NSView()
        spacer.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        spacer.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        trailing.setContentHuggingPriority(.required, for: .horizontal)
        trailing.setContentCompressionResistancePriority(.required, for: .horizontal)
        addArrangedSubview(spacer)
        addArrangedSubview(trailing)
        switch control {
        case is NSTextField where block.type == "Input":
            control.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.55).isActive = true
        case is NSSlider:
            control.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.4).isActive = true
        case is NSPopUpButton:
            control.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        default: break
        }
        heightAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true
    }

    func update(_ item: Block) {
        let changedByForm = model?.applyingForm == true && block.value != item.value
        block = item
        isHidden = (item.type == "Stamp" || item.type == "Watermark") && item["text"].text.isEmpty
        (control as? NSControl)?.setAccessibilityLabel(item.label.isEmpty ? nil : item.label)
        if item.type == "TextContent" {
            let size = item["size"].text
            caption.font = .systemFont(ofSize: size.hasPrefix("small") ? 12 : size.hasPrefix("large") ? 18 : 14)
        }
        switch control {
        case let drawing as DiagramView: drawing.update(item)
        case let header as SoundHeader: header.update(item)
        case let chart as Plot:
            caption.stringValue = item.label
            chart.update(item)
        case let toggle as NSSwitch:
            caption.stringValue = item.label
            toggle.state = item.value == .bool(true) ? .on : .off
        case let picker as NSDatePicker:
            caption.stringValue = item.label
            if let date = CalendarDay.date(item.value.text) {
                if picker.dateValue != date { picker.dateValue = date }
                picker.isEnabled = true
            } else { picker.isEnabled = false }
        case let segmented as NSSegmentedControl:
            caption.stringValue = item.label
            caption.isHidden = item.label.isEmpty
            segmented.controlSize = grouped ? .regular : .large
            if item.label.isEmpty { segmented.setAccessibilityLabel(item.options.joined(separator: " or ")) }
            segmented.segmentCount = item.options.count
            for (i, option) in item.options.enumerated() { segmented.setLabel(option, forSegment: i) }
            segmented.selectedSegment = item.options.firstIndex(of: item.value.text) ?? -1
            segmented.isEnabled = !item.options.isEmpty
        case let number as NSControl where item.type == "Slider" || item.type == "Stepper":
            guard let range = item.bounds, let value = item.value.number, range.contains(value) else { number.isEnabled = false; break }
            let formatted = value.formatted(.number.precision(.fractionLength(0...2)))
            if let stepperValue {
                caption.stringValue = item.label
                caption.textColor = grouped ? .labelColor : .secondaryLabelColor
                stepperValue.stringValue = formatted
            } else {
                caption.stringValue = item.label + "    " + formatted
            }
            if let slider = number as? NSSlider { slider.minValue = range.lowerBound; slider.maxValue = range.upperBound }
            if let stepper = number as? NSStepper { stepper.minValue = range.lowerBound; stepper.maxValue = range.upperBound }
            number.doubleValue = value
            number.isEnabled = true
        case let value as NSTextField where item.type == "Metric":
            caption.stringValue = item.label
            caption.textColor = grouped ? .labelColor : .secondaryLabelColor
            value.stringValue = item.value.text
            if changedByForm {
                value.wantsLayer = true
                value.layer?.cornerRadius = 6
                let pulse = CABasicAnimation(keyPath: "backgroundColor")
                pulse.fromValue = NSColor.systemYellow.withAlphaComponent(0.52).cgColor
                pulse.toValue = NSColor.clear.cgColor
                pulse.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.6 : 1.6
                pulse.timingFunction = CAMediaTimingFunction(name: .easeIn)
                value.layer?.add(pulse, forKey: "pdfValueChanged")
            }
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
            if grouped {
                caption.stringValue = item.label
                button.setAccessibilityLabel(item.label)
            } else { button.title = item.label }
            let needsHost = item.action?.steps.contains { step in
                switch step { case .openURL, .continueConversation, .custom: return true; default: return false }
            } == true
            let permitted = item.action?.steps.allSatisfy { step in
                if case .run(let id, _) = step { return model?.canRun(id) == true }
                return true
            } == true
            button.isEnabled = item.type == "Checkbox" || (permitted && (!needsHost || model?.hostReady == true))
            if item.type == "Checkbox" { button.state = item.value == .bool(true) ? .on : .off }
        case let field as NSTextField where item.type == "Input":
            caption.stringValue = item.label
            if let problem = item.validation {
                caption.stringValue += grouped ? "\n" + problem : "   ·   " + problem
                caption.textColor = .systemRed
            } else { caption.textColor = .labelColor }
            field.setAccessibilityLabel(caption.stringValue)
            if field.stringValue != item.value.text { field.stringValue = item.value.text }
        case let bar as NSProgressIndicator:
            bar.doubleValue = item.value.number ?? 0
            caption.stringValue = "Progress    \(item.value.text)%"
        case let map as AnswerMap: map.update([item])
        case let group as RadioGroup:
            caption.stringValue = item.label
            group.update(options: item.options, selected: item.value.text, label: item.label)
        case let pad as SignaturePad:
            caption.stringValue = item.label
            pad.setAccessibilityLabel(item.label)
            let strokes = Strokes.read(item.value)
            if pad.strokes != strokes { pad.strokes = strokes }
            (extra as? NSButton)?.isEnabled = !strokes.isEmpty
        case let stamp as StampView:
            stamp.text = item["text"].text
            stamp.tone = item["tone"].text
            stamp.setAccessibilityLabel(item["text"].text)
        case let quote as QuoteView: quote.update(item)
        case let look as LookAroundHost: look.update(item.pins.first)
        case is NSScrollView where item.type == "TextArea":
            caption.stringValue = item.label
            textView?.setAccessibilityLabel(item.label)
            if let textView, textView.string != item.value.text { textView.string = item.value.text }
        case let chart as ChartHost: chart.update(ChartData(item))
        case let grid as Grid: grid.update(item)
        default:
            caption.stringValue = item.lines.joined(separator: "\n")
        }
    }

    func textDidChange(_ notification: Notification) {
        if let textView { model?.edit(block.field, .string(textView.string)) }
    }

    @objc private func clearSignature() { model?.edit(block.field, .list([])) }

    func controlTextDidChange(_ notification: Notification) {
        if let field = control as? NSTextField { model?.edit(block.field, .string(field.stringValue)) }
    }

    @objc private func changed() {
        if let toggle = control as? NSSwitch {
            model?.edit(block.field, .bool(toggle.state == .on))
        } else if let picker = control as? NSDatePicker {
            model?.edit(block.field, .string(CalendarDay.string(picker.dateValue)))
        } else if let segments = control as? NSSegmentedControl, block.options.indices.contains(segments.selectedSegment) {
            model?.edit(block.field, .string(block.options[segments.selectedSegment]))
        } else if let number = control as? NSControl, block.type == "Slider" || block.type == "Stepper" {
            model?.edit(block.field, .number(number.doubleValue))
        } else if let menu = control as? NSPopUpButton, let selected = menu.titleOfSelectedItem {
            model?.edit(block.field, .string(selected))
        } else if block.type == "Checkbox", let button = control as? NSButton {
            model?.edit(block.field, .bool(button.state == .on))
        } else if let plan = block.action { model?.perform(plan, form: block.form) }
    }
}

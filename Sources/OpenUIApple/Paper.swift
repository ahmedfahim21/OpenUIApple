import AppKit
import OpenUILang
import PDFKit

/// Strokes drawn on a signature pad: each stroke is a list of x, y pairs from 0 to 1, origin bottom left.
enum Strokes {
    static func read(_ value: PropValue) -> [[CGPoint]] {
        value.array.map { stroke in
            let numbers = stroke.array.compactMap(\.number)
            return stride(from: 0, to: numbers.count - 1, by: 2).map { CGPoint(x: numbers[$0], y: numbers[$0 + 1]) }
        }.filter { !$0.isEmpty }
    }

    static func value(_ strokes: [[CGPoint]]) -> PropValue {
        .list(strokes.map { stroke in
            .list(stroke.flatMap { [PropValue.number(($0.x * 1000).rounded() / 1000), .number(($0.y * 1000).rounded() / 1000)] })
        })
    }

    /// Whether a value has the shape of drawn strokes. An empty list means unsigned.
    static func valid(_ value: PropValue) -> Bool {
        guard case .array = value.kind else { return false }
        return value.array.allSatisfy { stroke in
            if case .array = stroke.kind { return stroke.array.allSatisfy { $0.number != nil } }
            return false
        }
    }
}

extension Strokes {
    /// Paths fitted into `box`, for drawing in AppKit or as a PDF ink annotation.
    static func paths(_ strokes: [[CGPoint]], in box: CGRect) -> [NSBezierPath] {
        strokes.map { stroke in
            let path = NSBezierPath()
            path.lineWidth = 1.8
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            for (i, point) in stroke.enumerated() {
                let mapped = CGPoint(x: box.minX + point.x * box.width, y: box.minY + point.y * box.height)
                if i == 0 { path.move(to: mapped) } else { path.line(to: mapped) }
            }
            if stroke.count == 1, let only = stroke.first {
                path.line(to: CGPoint(x: box.minX + only.x * box.width + 0.5, y: box.minY + only.y * box.height))
            }
            return path
        }
    }
}

/// A pad that records a drawn signature and reports the strokes when the pen lifts.
final class SignaturePad: NSView {
    var strokes: [[CGPoint]] = [] { didSet { needsDisplay = true } }
    var onChange: (([[CGPoint]]) -> Void)?
    private var drawing: [CGPoint]?

    override var isFlipped: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        let frame = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        frame.fill()
        NSColor.separatorColor.setStroke()
        frame.lineWidth = 1
        frame.stroke()
        NSColor.tertiaryLabelColor.setFill()
        NSRect(x: 18, y: 26, width: bounds.width - 36, height: 0.5).fill()
        if strokes.isEmpty && drawing == nil {
            let hint = NSAttributedString(string: "Sign here", attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.tertiaryLabelColor])
            hint.draw(at: CGPoint(x: 18, y: 8))
        }
        NSColor.labelColor.setStroke()
        for path in Strokes.paths(strokes + (drawing.map { [$0] } ?? []), in: bounds) { path.stroke() }
    }

    private func point(_ event: NSEvent) -> CGPoint {
        let local = convert(event.locationInWindow, from: nil)
        return CGPoint(x: min(max(local.x / max(bounds.width, 1), 0), 1), y: min(max(local.y / max(bounds.height, 1), 0), 1))
    }

    override func mouseDown(with event: NSEvent) { drawing = [point(event)]; needsDisplay = true }

    override func mouseDragged(with event: NSEvent) {
        drawing?.append(point(event))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let stroke = drawing else { return }
        drawing = nil
        strokes.append(stroke)
        onChange?(strokes)
    }
}

/// A rubber stamp such as PAID or APPROVED, tilted like one pressed by hand.
final class StampView: NSView {
    var text = "" { didSet { needsDisplay = true; invalidateIntrinsicContentSize() } }
    var tone = "" { didSet { needsDisplay = true } }

    static func color(_ tone: String) -> NSColor {
        switch tone {
        case "positive": return .systemGreen
        case "negative": return .systemRed
        default: return .systemIndigo
        }
    }

    override var intrinsicContentSize: NSSize { NSSize(width: 60 + CGFloat(text.count) * 15, height: 64) }

    override func draw(_ dirtyRect: NSRect) {
        guard !text.isEmpty else { return }
        Self.draw(text, color: Self.color(tone), in: bounds)
    }

    /// Draws the stamp centred in `box` in the current graphics context. The PDF uses the same drawing.
    static func draw(_ text: String, color: NSColor, in box: CGRect) {
        let font = NSFont.monospacedSystemFont(ofSize: 20, weight: .regular)
        let label = NSAttributedString(string: text.uppercased(), attributes: [.font: font, .foregroundColor: color])
        let size = label.size()
        let frame = CGRect(x: -size.width / 2 - 14, y: -size.height / 2 - 6, width: size.width + 28, height: size.height + 12)
        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: box.midX, yBy: box.midY)
        transform.rotate(byDegrees: 8)
        transform.concat()
        color.withAlphaComponent(0.85).setStroke()
        let border = NSBezierPath(roundedRect: frame, xRadius: 6, yRadius: 6)
        border.lineWidth = 2.5
        border.stroke()
        label.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// A quoted passage with the reviewer's note beside a coloured bar.
final class QuoteView: NSStackView {
    private let bar = NSBox()
    private let quote = NSTextField(wrappingLabelWithString: "")
    private let note = NSTextField(wrappingLabelWithString: "")

    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .top
        spacing = 12
        bar.boxType = .custom
        bar.borderWidth = 0
        bar.cornerRadius = 1.5
        bar.widthAnchor.constraint(equalToConstant: 3).isActive = true
        quote.textColor = .secondaryLabelColor
        quote.font = .systemFont(ofSize: 13)
        quote.isSelectable = true
        note.font = .systemFont(ofSize: 14)
        note.isSelectable = true
        let text = NSStackView(views: [quote, note])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 4
        addArrangedSubview(bar)
        addArrangedSubview(text)
        bar.heightAnchor.constraint(equalTo: text.heightAnchor).isActive = true
    }

    required init?(coder: NSCoder) { nil }

    func update(_ block: Block) {
        bar.fillColor = Highlight.color(block["tone"].text).withAlphaComponent(1)
        quote.stringValue = "“" + block["quote"].text + "”"
        note.stringValue = block["note"].text
        note.isHidden = note.stringValue.isEmpty
        setAccessibilityElement(true)
        setAccessibilityLabel("Highlighted: " + block["quote"].text + ". " + block["note"].text)
    }
}

enum Highlight {
    static func color(_ tone: String) -> NSColor {
        tone == "warning" ? NSColor.systemRed.withAlphaComponent(0.32) : NSColor.systemYellow.withAlphaComponent(0.45)
    }

    /// The first passage on any page matching `quote`, ignoring case, line breaks and curly quotes.
    static func find(_ quote: String, in pdf: PDFDocument) -> (PDFPage, PDFSelection)? {
        let words = quote.split(whereSeparator: \.isWhitespace).map { word in
            NSRegularExpression.escapedPattern(for: String(word))
                .replacingOccurrences(of: "'", with: "['’]").replacingOccurrences(of: "’", with: "['’]")
                .replacingOccurrences(of: "\"", with: "[\"“”]").replacingOccurrences(of: "“", with: "[\"“”]")
                .replacingOccurrences(of: "”", with: "[\"“”]")
        }
        guard !words.isEmpty, let pattern = try? NSRegularExpression(pattern: words.joined(separator: "\\s+"), options: [.caseInsensitive]) else { return nil }
        for index in 0..<pdf.pageCount {
            guard let page = pdf.page(at: index), let text = page.string else { continue }
            guard let match = pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let selection = page.selection(for: match.range) else { continue }
            return (page, selection)
        }
        return nil
    }

    /// Adds highlight annotations over every line of `selection` and a note icon in the margin.
    static func mark(_ selection: PDFSelection, on page: PDFPage, note: String, tone: String) {
        let color = color(tone)
        var top: CGRect?
        for line in selection.selectionsByLine() {
            let bounds = line.bounds(for: page)
            guard bounds.width > 0 else { continue }
            let mark = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
            mark.color = color
            mark.contents = note
            mark.quadrilateralPoints = [
                NSValue(point: CGPoint(x: 0, y: bounds.height)), NSValue(point: CGPoint(x: bounds.width, y: bounds.height)),
                NSValue(point: .zero), NSValue(point: CGPoint(x: bounds.width, y: 0))
            ]
            page.addAnnotation(mark)
            if top == nil { top = bounds }
        }
        guard let top, !note.isEmpty else { return }
        let media = page.bounds(for: .mediaBox)
        let icon = PDFAnnotation(bounds: CGRect(x: media.maxX - 34, y: top.maxY - 18, width: 18, height: 18), forType: .text, withProperties: nil)
        icon.iconType = .comment
        icon.color = color.withAlphaComponent(1)
        icon.contents = note
        page.addAnnotation(icon)
    }
}

extension AppleDocument {
    /// Highlights each quoted passage from the answer's `Highlight` components in a PDF you already have.
    ///
    /// Give the model the text of a document, such as a lease the person opened, and ask it to flag
    /// clauses with `Highlight(quote, note, tone)`. Then pass the same PDF here. Each quote is found
    /// regardless of case, line breaks and curly quotes, highlighted on every line it spans, and its note
    /// added as a comment in the margin. Open the result in a `PDFView` or save it.
    ///
    /// ```swift
    /// let lease = PDFDocument(url: leaseURL)!
    /// let missing = document.annotate(lease)
    /// pdfView.document = lease
    /// ```
    ///
    /// - Returns: An issue with the code `quote-not-found` for every quote missing from the PDF, so
    ///   you can tell the person instead of silently showing fewer highlights.
    @discardableResult
    public func annotate(_ pdf: PDFDocument) -> [Issue] {
        var missing: [Issue] = []
        for block in blocks where block.type == "Highlight" {
            let quote = block["quote"].text
            guard let (page, selection) = Highlight.find(quote, in: pdf) else {
                missing.append(Issue(code: "quote-not-found", statementId: block.statement, "Not in the PDF: “" + quote + "”"))
                continue
            }
            Highlight.mark(selection, on: page, note: block["note"].text, tone: block["tone"].text)
        }
        return missing
    }
}

/// Radio buttons for a short list of options, all visible at once.
final class RadioGroup: NSStackView {
    private(set) var options: [String] = []
    var onSelect: ((String) -> Void)?

    func update(options next: [String], selected: String, label: String) {
        if next != options {
            options = next
            for view in arrangedSubviews { view.removeFromSuperview() }
            orientation = .vertical
            alignment = .leading
            spacing = 6
            for option in next {
                addArrangedSubview(NSButton(radioButtonWithTitle: option, target: self, action: #selector(pick(_:))))
            }
        }
        for case let button as NSButton in arrangedSubviews { button.state = button.title == selected ? .on : .off }
        setAccessibilityElement(true)
        setAccessibilityRole(.radioGroup)
        setAccessibilityLabel(label)
    }

    @objc private func pick(_ sender: NSButton) { onSelect?(sender.title) }
}

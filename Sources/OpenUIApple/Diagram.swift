import AppKit
import CoreText
import OpenUILang

/// A small, inert drawing language. All measurements are in a 600 × 240 top-left canvas.
/// No SVG/XML parser, external resources, scripts or arbitrary fonts.
struct Diagram {
    struct Mark {
        let kind, ink: String
        let coordinates: [CGFloat]
        let text: String?

        init?(_ value: PropValue) {
            let cells = value.array
            guard (4...66).contains(cells.count), cells[0].isString, cells[1].isString else { return nil }
            kind = cells[0].text
            ink = cells[1].text
            guard Diagram.palette[ink] != nil else { return nil }
            let words = kind == "text"
            let numbers = cells.dropFirst(2).dropLast(words ? 1 : 0)
            coordinates = numbers.compactMap { $0.number.map { CGFloat($0) } }
            guard coordinates.count == numbers.count, coordinates.allSatisfy({ abs($0) <= 1200 }) else { return nil }
            switch kind {
            case "rect", "ellipse":
                guard coordinates.count == 4, coordinates[2] > 0, coordinates[3] > 0 else { return nil }
            case "line": guard coordinates.count == 4 else { return nil }
            case "circle": guard coordinates.count == 3, coordinates[2] > 0 else { return nil }
            case "polygon", "polyline":
                guard coordinates.count >= 6, coordinates.count.isMultiple(of: 2) else { return nil }
            case "curve": guard coordinates.count == 8 else { return nil }
            case "text":
                guard coordinates.count == 2, let label = cells.last, label.isString,
                      (1...80).contains(label.text.utf16.count) else { return nil }
            default: return nil
            }
            text = words ? cells.last?.text : nil
        }
    }

    static let palette: [String: NSColor] = [
        "ink": .labelColor, "muted": .secondaryLabelColor, "paper": .controlBackgroundColor,
        "blue": .systemBlue, "teal": NSColor(srgbRed: 0.0, green: 0.43, blue: 0.46, alpha: 1), "green": .systemGreen, "orange": .systemOrange,
        "indigo": .systemIndigo, "pink": .systemPink, "white": .white, "gray": NSColor(srgbRed: 0.36, green: 0.37, blue: 0.41, alpha: 1)
    ]
    let label: String
    let marks: [Mark]

    init?(_ block: Block) {
        let rows = block["marks"].array
        guard !block.label.isEmpty, (1...128).contains(rows.count) else { return nil }
        label = block.label
        marks = rows.compactMap(Mark.init)
        guard marks.count == rows.count else { return nil }
    }

    func draw(in context: CGContext, size: CGSize) {
        context.saveGState()
        defer { context.restoreGState() }
        let scale = min(size.width / 600, size.height / 240)
        context.translateBy(x: (size.width - 600 * scale)/2, y: (size.height - 240 * scale)/2)
        context.scaleBy(x: scale, y: scale)
        let surface = CGPath(roundedRect: CGRect(x: 0, y: 0, width: 600, height: 240),
                             cornerWidth: 18, cornerHeight: 18, transform: nil)
        context.addPath(surface)
        context.clip()
        context.setFillColor(NSColor.controlBackgroundColor.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: 600, height: 240))
        context.setLineWidth(3)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for mark in marks {
            guard let color = Self.palette[mark.ink] else { continue }
            context.setFillColor(color.cgColor)
            context.setStrokeColor(color.cgColor)
            let v = mark.coordinates
            func point(_ i: Int) -> CGPoint { CGPoint(x: v[i], y: v[i+1]) }
            switch mark.kind {
            case "rect", "ellipse":
                let box = CGRect(x: v[0], y: v[1], width: v[2], height: v[3])
                if mark.kind == "ellipse" { context.fillEllipse(in: box) }
                else {
                    let radius = min(9, min(box.width, box.height)/2)
                    context.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    context.fillPath()
                }
            case "circle":
                context.fillEllipse(in: CGRect(x: v[0]-v[2], y: v[1]-v[2], width: 2*v[2], height: 2*v[2]))
            case "text":
                guard let text = mark.text else { continue }
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text,
                    attributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: color]))
                context.saveGState()
                context.translateBy(x: v[0], y: v[1])
                context.scaleBy(x: 1, y: -1)
                context.textMatrix = .identity
                context.textPosition = .zero
                CTLineDraw(line, context)
                context.restoreGState()
            default:
                context.beginPath()
                context.move(to: point(0))
                if mark.kind == "curve" { context.addCurve(to: point(6), control1: point(2), control2: point(4)) }
                else {
                    for i in stride(from: 2, to: v.count, by: 2) { context.addLine(to: point(i)) }
                }
                if mark.kind == "polygon" { context.closePath(); context.fillPath() }
                else { context.strokePath() }
            }
        }
    }
}

final class DiagramView: NSView {
    override var isFlipped: Bool { true }
    private var drawing: Diagram?
    func update(_ block: Block) {
        drawing = Diagram(block)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(block.label)
        setAccessibilityValue(drawing?.marks.compactMap(\.text).joined(separator: ", "))
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        if let context = NSGraphicsContext.current?.cgContext { drawing?.draw(in: context, size: bounds.size) }
    }
}

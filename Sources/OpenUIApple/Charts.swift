import AppKit

/// Vector charts stay sharp when the window moves between displays.
final class Plot: NSView {
    private var samples: [Double] = []
    private var ring = false

    func update(_ block: Block) {
        ring = block.type == "Gauge"
        let next = ring ? [block.value.number ?? 0] : block["values"].array.compactMap(\.number)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel(block.label)
        setAccessibilityValue(next.map { $0.formatted() }.joined(separator: ", ") + (ring ? "%" : ""))
        guard next != samples else { return }
        samples = next
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let first = samples.first else { return }
        let frame = bounds.insetBy(dx: 6, dy: 8)
        guard frame.width > 0, frame.height > 0 else { return }
        if ring {
            let center = NSPoint(x: frame.midX, y: frame.midY)
            let radius = min(frame.width, frame.height) / 2
            for (value, color) in [(100.0, NSColor.systemIndigo.withAlphaComponent(0.13)), (min(100,max(0,first)), NSColor.systemIndigo)] {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - value * 3.6, clockwise: true)
                arc.lineWidth = 9
                arc.lineCapStyle = .round
                color.setStroke()
                arc.stroke()
            }
            let label = NSAttributedString(string: first.formatted(.number.precision(.fractionLength(0))) + "%", attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 19, weight: .regular),
                .foregroundColor: NSColor.labelColor
            ])
            label.draw(at: NSPoint(x: center.x - label.size().width/2, y: center.y - label.size().height/2))
            return
        }
        guard let low = samples.min(), let high = samples.max(), (high - low).isFinite, samples.count > 1 else { return }
        let path = NSBezierPath()
        for (index, value) in samples.enumerated() {
            let relative = high == low ? 0.5 : (value - low) / (high - low)
            let point = NSPoint(x: frame.minX + frame.width * CGFloat(index) / CGFloat(samples.count - 1),
                                y: frame.minY + relative * frame.height)
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.lineWidth = 2.5
        path.lineJoinStyle = .round
        NSColor.systemTeal.setStroke()
        path.stroke()
        path.line(to: NSPoint(x: frame.maxX, y: frame.minY))
        path.line(to: NSPoint(x: frame.minX, y: frame.minY))
        path.close()
        NSGradient(starting: .systemTeal.withAlphaComponent(0.03), ending: .systemTeal.withAlphaComponent(0.32))?.draw(in: path, angle: 90)
    }
}

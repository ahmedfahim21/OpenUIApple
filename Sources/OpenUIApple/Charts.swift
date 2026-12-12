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
            for (value, color) in [(100.0, NSColor.systemPink.withAlphaComponent(0.13)), (min(100,max(0,first)), NSColor.systemPink)] {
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
        let grid = NSBezierPath()
        for step in 0...3 {
            let y = frame.minY + CGFloat(step) * frame.height / 3
            grid.move(to: .init(x: frame.minX, y: y))
            grid.line(to: .init(x: frame.maxX, y: y))
        }
        NSColor.separatorColor.withAlphaComponent(0.15).setStroke()
        grid.stroke()
        let path = NSBezierPath()
        let points = NSBezierPath()
        for (index, value) in samples.enumerated() {
            let relative = high == low ? 0.5 : (value - low) / (high - low)
            let point = NSPoint(x: frame.minX + frame.width * CGFloat(index) / CGFloat(samples.count - 1),
                                y: frame.minY + relative * frame.height)
            if index == 0 {
                path.move(to: point)
            } else {
                let previous = path.currentPoint
                let mid = (previous.x + point.x) / 2
                path.curve(to: point, controlPoint1: .init(x: mid, y: previous.y), controlPoint2: .init(x: mid, y: point.y))
            }
            if samples.count <= 20 || index == samples.count - 1 {
                points.appendOval(in: .init(x: point.x - 3, y: point.y - 3, width: 6, height: 6))
            }
        }
        path.lineWidth = 2.5
        path.lineJoinStyle = .round
        NSColor.systemIndigo.setStroke()
        path.stroke()
        path.line(to: NSPoint(x: frame.maxX, y: frame.minY))
        path.line(to: NSPoint(x: frame.minX, y: frame.minY))
        path.close()
        NSGradient(starting: .systemIndigo.withAlphaComponent(0.02), ending: .systemIndigo.withAlphaComponent(0.24))?.draw(in: path, angle: 90)
        NSColor.systemIndigo.setFill()
        points.fill()
    }
}

/// A scalable audio header drawn in display points. Text stays selectable by VoiceOver.
final class SoundHeader: NSView {
    private let heading = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        for label in [heading, detail] {
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            addSubview(label)
        }
        heading.font = .systemFont(ofSize: 36, weight: .regular)
        detail.font = .systemFont(ofSize: 15)
        heading.textColor = .white
        detail.textColor = .white.withAlphaComponent(0.92)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 116),
            heading.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 28),
            heading.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
            heading.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            detail.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            detail.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 4),
            detail.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20)
        ])
    }

    required init?(coder: NSCoder) { nil }

    func update(_ item: Block) {
        heading.stringValue = item["text"].text
        detail.stringValue = item.label
    }

    override func draw(_ dirtyRect: NSRect) {
        let panel = NSBezierPath(roundedRect: bounds, xRadius: 22, yRadius: 22)
        panel.addClip()
        NSGradient(colors: [
            NSColor(srgbRed: 0.14, green: 0.09, blue: 0.35, alpha: 1),
            NSColor(srgbRed: 0.37, green: 0.19, blue: 0.73, alpha: 1),
            NSColor(srgbRed: 0.97, green: 0.29, blue: 0.49, alpha: 1)
        ])?.draw(in: bounds, angle: 10)
        let start = max(bounds.width * 0.39, heading.frame.maxX + 12)
        for line in 0..<60 {
            let t = Double(line) / 60
            let path = NSBezierPath()
            path.lineWidth = 1.2
            for step in 0...160 {
                let u = Double(step) / 160
                let x = start + u * (bounds.width - start)
                let y = bounds.midY + (sin(u * 9 + t * 2.6) * 48 + cos(u * 15 - t * 1.8) * 21 + (t - 0.5) * 48) * min(1, u * 2) * bounds.height / 148
                let p = NSPoint(x: x, y: y)
                if step == 0 { path.move(to: p) } else { path.line(to: p) }
            }
            NSColor(srgbRed: 1, green: 0.64 + t * 0.36, blue: 0.96, alpha: 0.13 + t * 0.42).setStroke()
            path.stroke()
        }
    }
}

final class ValueBar: NSView {
    var proportion: Double = 0 { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.quaternaryLabelColor.withAlphaComponent(0.10).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
        guard proportion > 0 else { return }
        let fill = NSRect(x: 0, y: 0, width: bounds.width * proportion, height: bounds.height)
        NSGradient(starting: .systemIndigo, ending: .systemPurple)?.draw(
            in: NSBezierPath(roundedRect: fill, xRadius: 4, yRadius: 4), angle: 0)
    }
}

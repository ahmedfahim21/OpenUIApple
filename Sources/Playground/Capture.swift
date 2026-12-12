import AppKit
import ScreenCaptureKit

private final class Backdrop: NSView {
    override func draw(_ rect: NSRect) {
        let night = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let colors: [NSColor] = night
            ? [.init(srgbRed: 0.12, green: 0.16, blue: 0.35, alpha: 1),
               .init(srgbRed: 0.35, green: 0.25, blue: 0.56, alpha: 1),
               .init(srgbRed: 0.10, green: 0.29, blue: 0.43, alpha: 1)]
            : [.init(srgbRed: 0.72, green: 0.84, blue: 1, alpha: 1),
               .init(srgbRed: 0.87, green: 0.80, blue: 0.99, alpha: 1),
               .init(srgbRed: 1, green: 0.84, blue: 0.81, alpha: 1)]
        NSGradient(colors: colors)?.draw(in: bounds, angle: 28)
        let shade = NSShadow()
        shade.shadowOffset = NSSize(width: 0, height: -8)
        shade.shadowBlurRadius = 32
        shade.shadowColor = NSColor(srgbRed: 0.1, green: 0.05, blue: 0.23, alpha: 0.32)
        shade.set()
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 64, dy: 48), xRadius: 14, yRadius: 14).fill()
    }
}

@available(macOS 14.4, *)
extension Studio {
    /// Capture only the playground and its backdrop, even if another app overlaps.
    func capture(_ file: String) async throws {
        guard let screen = window.screen else { throw CaptureFailure.missingWindow }
        let budget = CommandLine.arguments.contains("--travel")
        if budget {
            sampleList.selectRowIndexes([1], byExtendingSelection: false)
            inspectorItem.isCollapsed = false
        }
        let width = min(budget ? 1260 : 1150, screen.frame.width - 128)
        let height = min(budget ? 628 : 820, screen.frame.height - 116)
        window.setFrame(NSRect(x: floor(screen.frame.midX - width / 2),
                               y: floor(screen.frame.midY - height / 2),
                               width: width, height: height), display: true)
        let bounds = window.frame.insetBy(dx: -64, dy: -48)
        let background = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
        background.appearance = window.appearance
        background.hasShadow = false
        background.contentView = Backdrop()
        background.ignoresMouseEvents = true
        background.order(.below, relativeTo: window.windowNumber)
        defer { background.orderOut(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        for _ in 0..<24 where !window.isKeyWindow {
            try await Task.sleep(for: .milliseconds(100))
        }
        guard window.isKeyWindow else { throw CaptureFailure.inactive }
        try await Task.sleep(for: .milliseconds(destination == .map ? 2000 : 350))
        guard window.isKeyWindow else { throw CaptureFailure.inactive }
        print("Capture bounds", bounds, "screen", screen.frame, "active", NSApp.isActive, "key", window.isKeyWindow)
        let content = try await SCShareableContent.currentProcess
        let selected = content.windows.filter { [window.windowNumber, background.windowNumber].contains(Int($0.windowID)) }
        guard selected.count == 2,
              let display = content.displays.first(where: { $0.displayID == screen.deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID }) else {
            throw CaptureFailure.missingWindow
        }
        let filter = SCContentFilter(display: display, including: selected)
        let config = SCStreamConfiguration()
        config.showsCursor = false
        config.ignoreShadowsDisplay = false
        config.sourceRect = CGRect(x: bounds.minX - screen.frame.minX, y: screen.frame.maxY - bounds.maxY,
                                   width: bounds.width, height: bounds.height)
        config.width = Int(bounds.width * screen.backingScaleFactor)
        config.height = Int(bounds.height * screen.backingScaleFactor)
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        guard let bytes = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try bytes.write(to: URL(fileURLWithPath: file), options: .atomic)
    }
    enum CaptureFailure: Error { case inactive, missingWindow }
}

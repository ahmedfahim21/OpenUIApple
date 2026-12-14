import AppKit
import ScreenCaptureKit

@available(macOS 14.4, *)
extension Studio {
    /// With --gallery, the capture path is a directory of native window captures.
    func capture(_ path: String) async throws {
        let output = URL(fileURLWithPath: path)
        if CommandLine.arguments.contains("--gallery") {
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            for (index, example) in Example.all.enumerated() {
                if let start = CommandLine.arguments.firstIndex(of: "--only") {
                    guard CommandLine.arguments.dropFirst(start + 1).contains(example.title) else { continue }
                }
                if CommandLine.arguments.contains("--mapkit"), example.destination != .map { continue }
                if destination != example.destination {
                    guard let segment = Destination.allCases.firstIndex(of: example.destination) else {
                        throw CaptureFailure.missingExample
                    }
                    targets.selectedSegment = segment
                    switchTarget()
                }
                guard let row = visibleSamples.firstIndex(of: index) else { throw CaptureFailure.missingExample }
                sampleList.selectRowIndexes([row], byExtendingSelection: false)
                guard sample == index else { throw CaptureFailure.missingExample }
                inspectorItem.isCollapsed = ["Catering order", "Workshop plan"].contains(example.title) || (destination != .pdf && !["Travel budget", "Print quote", "Meeting planner"].contains(example.title))
                try await captureWindow(output.appendingPathComponent(example.title + ".png"), exportPDF: true)
            }
        } else {
            // With --ask, capture the finished live answer.
            while live != nil { try await Task.sleep(for: .milliseconds(50)) }
            if CommandLine.arguments.contains("--travel") {
                sampleList.selectRowIndexes([1], byExtendingSelection: false)
                inspectorItem.isCollapsed = false
            }
            try await captureWindow(output)
        }
    }

    // Capture only this process’s window. Losing focus while waiting for MapKit does not change its identity.
    private func captureWindow(_ file: URL, exportPDF: Bool = false) async throws {
        guard let screen = window.screen else { throw CaptureFailure.missingWindow }
        let compact = destination == .app && !inspectorItem.isCollapsed
        let width = min(destination == .map ? 1200 : (inspectorItem.isCollapsed ? 1150 : 1260), screen.visibleFrame.width)
        let height = min(destination == .map ? (width * 9 / 16).rounded() : (compact && inspectedKey == nil ? 640 : 820), screen.visibleFrame.height)
        window.setFrame(NSRect(x: floor(screen.visibleFrame.midX - width / 2),
                               y: floor(screen.visibleFrame.midY - height / 2),
                               width: width, height: height), display: true)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        for _ in 0..<24 where !window.isKeyWindow {
            try await Task.sleep(for: .milliseconds(100))
        }
        try await settle(Example.all[sample].title)
        if destination == .pdf {
            for _ in 0..<1000 where snapshotting { try await Task.sleep(for: .milliseconds(20)) }
            guard !snapshotting, issue.textColor != .systemRed,
                  let preview = pdf.document, let page = preview.page(at: 0) else {
                throw CaptureFailure.missingExample
            }
            if exportPDF {
                let output = file.deletingPathExtension().appendingPathExtension("pdf")
                guard preview.write(to: output) else { throw CocoaError(.fileWriteUnknown) }
            }
            // Finish the inspector collapse before measuring the two preview panes.
            try await Task.sleep(for: .milliseconds(400))
            window.contentView?.layoutSubtreeIfNeeded()
            pdf.autoScales = false
            pdf.minScaleFactor = 0.1
            let bounds = page.bounds(for: .mediaBox)
            pdf.scaleFactor = min((pdf.bounds.height - 24) / bounds.height, (pdf.bounds.width - 36) / bounds.width)
            pdf.goToFirstPage(nil)
            guard bounds.width * pdf.scaleFactor <= pdf.bounds.width - 16 else {
                throw CaptureFailure.missingExample
            }
        }
        try await Task.sleep(for: .milliseconds(destination == .app ? 500 : 2300))
        if destination == .map {
            for _ in 0..<150 where !map.isFullyRendered { try await Task.sleep(for: .milliseconds(100)) }
            guard map.isFullyRendered else { throw CaptureFailure.incompleteMap }
        }
        let content = try await SCShareableContent.currentProcess
        guard let target = content.windows.first(where: { Int($0.windowID) == window.windowNumber }) else {
            throw CaptureFailure.missingWindow
        }
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let config = SCStreamConfiguration()
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        config.width = Int(window.frame.width * screen.backingScaleFactor)
        config.height = Int(window.frame.height * screen.backingScaleFactor)
        let image: CGImage
        do {
            image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        } catch let error as NSError where error.domain == "com.apple.ScreenCaptureKit.SCStreamErrorDomain" && error.code == -3811 {
            NSLog("Capture failed for %@, retrying after a pause: %@", file.lastPathComponent, error.localizedDescription)
            try await Task.sleep(for: .seconds(1))
            image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        }
        guard image.width == config.width, image.height == config.height, window.frame.height >= 600 else {
            throw CaptureFailure.unexpectedSize
        }
        guard let bytes = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try bytes.write(to: file, options: .atomic)
    }

    enum CaptureFailure: Error { case missingWindow, missingExample, unexpectedSize, incompleteMap }
}

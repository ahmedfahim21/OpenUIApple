import AppKit
import PDFKit
import OpenUIApple

@MainActor
final class Studio: NSObject, NSApplicationDelegate, NSTextViewDelegate {
    let document: AppleDocument
    let window = NSWindow(contentRect: .init(x: 0, y: 0, width: 1280, height: 800),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    var sample = 0
    var sampleButtons: [NSButton] = []
    let speeds = NSPopUpButton()
    let editor = NSTextView()
    let inspector = NSTextView()
    let answer = AnswerView()
    let pdf = PDFView()
    let map = AnswerMap()
    let status = NSTextField(labelWithString: "")
    let panel = Canvas()
    lazy var targets = NSSegmentedControl(labels: ["AppKit", "PDFKit", "MapKit"], trackingMode: .selectOne, target: self, action: #selector(switchTarget))
    lazy var replay = NSButton(title: "Replay", target: self, action: #selector(play))
    lazy var export = NSButton(title: "Export PDF…", target: self, action: #selector(save))
    var timer: Timer?
    var remaining = Substring()
    var dirty = true

    override init() {
        do { document = try AppleDocument() }
        catch { fatalError("Cannot initialize the component schema: \(error)") }
        super.init()
    }

    func scroll(_ text: NSTextView) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 12
        text.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        text.isRichText = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.allowsUndo = true
        text.textContainerInset = .init(width: 12, height: 14)
        text.autoresizingMask = [.width]
        text.isVerticallyResizable = true
        text.textContainer?.widthTracksTextView = true
        scroll.documentView = text
        return scroll
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let main = NSMenu()
        let app = NSMenu()
        app.addItem(withTitle: "Quit Playground", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = app
        let edit = NSMenu(title: "Edit")
        for (title, key) in [("Undo","z"), ("Redo","Z"), ("Cut","x"), ("Copy","c"), ("Paste","v"), ("Select All","a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(title == "Select All" ? "selectAll:" : title.lowercased() + ":"), keyEquivalent: key)
        }
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = main
        window.title = "OpenUI Apple   /   Playground"
        window.minSize = NSSize(width: 1120, height: 680)
        window.center()
        speeds.addItems(withTitles: ["Slow", "Normal", "Fast"])
        speeds.selectItem(at: 1)
        targets.selectedSegment = 0
        editor.delegate = self
        inspector.isEditable = false
        pdf.autoScales = true
        pdf.displayMode = .singlePageContinuous
        let brand = NSTextField(labelWithString: "OpenUI Apple")
        brand.font = .systemFont(ofSize: 22)
        brand.widthAnchor.constraint(equalToConstant: 160).isActive = true
        replay.image = NSImage(systemSymbolName: "play.fill", accessibilityDescription: nil)
        replay.imagePosition = .imageLeading
        replay.bezelColor = .systemIndigo
        status.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        status.textColor = .secondaryLabelColor
        let bar = NSStackView(views: [brand, targets, NSView(), speeds, replay, NSButton(title: "Reset", target: self, action: #selector(loadExample)), export])
        let code = scroll(editor)
        let details = scroll(inspector)
        let left = NSStackView(views: [NSTextField(labelWithString: "OpenUI Lang"), code, status, details])
        left.orientation = .vertical
        left.alignment = .leading
        let side = browser()
        let body = NSStackView(views: [side, panel, left])
        panel.wantsLayer = true
        panel.layer?.cornerRadius = 20
        body.spacing = 16
        body.distribution = .fill
        bar.distribution = .fill
        left.distribution = .fill
        let layout = NSStackView(views: [bar, body])
        layout.orientation = .vertical
        layout.distribution = .fill
        layout.spacing = 16
        layout.edgeInsets = .init(top: 16, left: 18, bottom: 18, right: 18)
        let content = StudioBackground(frame: window.contentLayoutRect)
        window.contentView = content
        layout.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(layout)
        NSLayoutConstraint.activate([
            layout.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            layout.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            layout.topAnchor.constraint(equalTo: content.topAnchor),
            layout.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        answer.drawsBackground = true
        answer.backgroundColor = .textBackgroundColor
        for view in [answer, pdf, map] {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.wantsLayer = true
            view.layer?.cornerRadius = 14
            panel.addSubview(view)
            NSLayoutConstraint.activate([view.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),
                view.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -24), view.topAnchor.constraint(equalTo: panel.topAnchor, constant: 24),
                view.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -24)])
        }
        NSLayoutConstraint.activate([
            bar.widthAnchor.constraint(equalTo: layout.widthAnchor, constant: -36),
            body.widthAnchor.constraint(equalTo: bar.widthAnchor),
            left.widthAnchor.constraint(equalTo: body.widthAnchor, multiplier: 0.32),
            side.widthAnchor.constraint(equalToConstant: 160),
            side.heightAnchor.constraint(equalTo: body.heightAnchor),
            left.heightAnchor.constraint(equalTo: body.heightAnchor),
            panel.heightAnchor.constraint(equalTo: body.heightAnchor),
            code.widthAnchor.constraint(equalTo: left.widthAnchor),
            details.widthAnchor.constraint(equalTo: left.widthAnchor),
            details.heightAnchor.constraint(equalTo: left.heightAnchor, multiplier: 0.30)
        ])
        document.onChange = { [weak self] in self?.refresh() }
        loadExample()
        if CommandLine.arguments.contains("--examples") {
            do { try generateExamples() }
            catch { fatalError("Example verification failed: \(error)") }
            NSApp.terminate(nil)
            return
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    @objc func loadExample() {
        for button in sampleButtons {
            button.state = button.tag == sample ? .on : .off
            button.contentTintColor = button.tag == sample ? .systemIndigo : .secondaryLabelColor
            button.layer?.backgroundColor = button.tag == sample ? NSColor.systemIndigo.withAlphaComponent(0.12).cgColor : nil
        }
        editor.string = Example.all[sample].source
        editor.scrollToBeginningOfDocument(nil)
        editor.undoManager?.removeAllActions()
        apply()
    }

    func textDidChange(_ notification: Notification) { apply() }

    func apply() {
        highlight()
        stop()
        document.reset()
        document.push(editor.string)
        document.finish()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        replay.title = "Replay"
        editor.isEditable = true
    }

    @objc func play() {
        if timer != nil {
            document.push(String(remaining))
            stop()
            document.finish()
            return
        }
        remaining = editor.string[...]
        editor.isEditable = false
        replay.title = "Finish"
        timer = Timer.scheduledTimer(timeInterval: 0.055, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        document.reset()
    }

    @objc func tick() {
        let chunk = remaining.prefix([2, 7, 24][speeds.indexOfSelectedItem])
        remaining = remaining.dropFirst(chunk.count)
        document.push(String(chunk))
        if remaining.isEmpty {
            stop()
            document.finish()
        }
    }

    func refresh() {
        dirty = true
        answer.display(document)
        targets.setEnabled(document.hasMap, forSegment: 2)
        if !document.hasMap && targets.selectedSegment == 2 { targets.selectedSegment = 0 }
        replay.isEnabled = !editor.string.isEmpty
        export.isEnabled = timer == nil && document.errors.isEmpty && !document.nodes.isEmpty
        let state = document.state.sorted { $0.key < $1.key }.map { "\($0.key) = \($0.value)" }
        status.stringValue = "\(timer == nil ? "Ready" : "Streaming")   ·   \(document.nodes.count) nodes   ·   \(document.errors.count) diagnostics"
        inspector.string = (document.errors + state + document.nodes).joined(separator: "\n")
        switchTarget()
    }

    @objc func switchTarget() {
        answer.isHidden = targets.selectedSegment != 0
        pdf.isHidden = targets.selectedSegment != 1
        map.isHidden = targets.selectedSegment != 2
        if !map.isHidden { map.display(document) }
        if !pdf.isHidden && dirty {
            do {
                pdf.document = try document.pdf()
                pdf.document?.pagesAllowEditing(timer == nil)
                dirty = false
            } catch { pdf.document = nil; NSApp.presentError(error) }
        }
    }

    @objc func save() {
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.pdf]
        dialog.nameFieldStringValue = "Answer.pdf"
        guard dialog.runModal() == .OK, let url = dialog.url else { return }
        do {
            let output: PDFDocument
            if !dirty, let preview = pdf.document { output = preview }
            else { output = try document.pdf() }
            guard let data = output.dataRepresentation() else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: url, options: .atomic)
        } catch { NSApp.presentError(error) }
    }
}

extension PDFDocument {
    func pagesAllowEditing(_ allowed: Bool) {
        for i in 0..<pageCount {
            page(at: i)?.annotations.forEach { $0.isReadOnly = !allowed }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let studio = Studio()
    app.setActivationPolicy(.regular)
    app.delegate = studio
    withExtendedLifetime(studio) { app.run() }
}

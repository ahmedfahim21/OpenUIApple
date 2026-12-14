import AppKit
import SwiftUI
import PDFKit
import OpenUIApple

@MainActor
final class Studio: NSObject, NSApplicationDelegate, NSTextViewDelegate, NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(save) { return canExport }
        if menuItem.action == #selector(play) { return replay.isEnabled }
        return true
    }
    var canExport: Bool {
        !streaming && liveError == nil && document.pendingTools.isEmpty && document.toolFailures.isEmpty
            && document.errors.isEmpty && !document.nodes.isEmpty && !snapshotting
    }
    let document: AppleDocument
    let window = StudioWindow(contentRect: .init(x: 0, y: 0, width: 1150, height: 776),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    var sample = 0
    var destination = Destination.app
    let search = NSSearchField()
    let index: ComponentSearch
    var availableSamples = Destination.app.samples
    var visibleSamples = Destination.app.samples
    var selections: [Destination: Int] = [:]
    var updatingSidebar = false
    let sectionLabel = NSTextField(labelWithString: Destination.app.section)
    var drafts: [Int: String] = [:]
    let speeds = NSPopUpButton()
    let requestLabel = NSTextField(wrappingLabelWithString: "")
    let hintLabel = NSTextField(wrappingLabelWithString: "")
    /// Hands host events to the studio, which exists only after the document.
    final class Relay { var handle: ((HostAction) -> Void)? }
    let relay = Relay()
    var notice: String?
    var lastEvent: String?
    let editor = NSTextView()
    let inspector = NSTextView()
    let componentPicker = NSPopUpButton()
    var checkpoints: [Int: String] = [:]
    var appearances: [String: NSAppearance.Name] = [:]
    lazy var appearancePicker = NSSegmentedControl(labels: ["Inherit", "Light", "Dark"], trackingMode: .selectOne,
                                                     target: self, action: #selector(changeAppearance))
    var inspectedKey: String?
    var inspectedKeys: [String] = []
    var inspectedTitles: [String] = []
    let answer = AnswerView()
    let pdf = PDFView()
    private var fullWidth: [NSLayoutConstraint] = []
    private var sideBySide: [NSLayoutConstraint] = []
    private lazy var compare = NSButton(checkboxWithTitle: "Show AppKit beside PDF", target: self, action: #selector(updateComparison))
    private var patch: String?
    var appliedPatch: String?
    var form: AnswerForm?
    lazy var applyButton = NSButton(title: "Apply Changes", target: self, action: #selector(applyForm))
    let map = AnswerMap()
    let status = NSTextField(labelWithString: "")
    let panel = Canvas()
    let companion = NSHostingView(rootView: AnyView(EmptyView()))
    var previewFile: SavedAnswer?
    let inspectorPane = NSStackView()
    let split = NSSplitViewController()
    var inspectorItem: NSSplitViewItem!
    let sampleList = NSTableView()
    let issue = NSTextField(labelWithString: "")

    lazy var targets = NSSegmentedControl(labels: Destination.allCases.map(\.rawValue), trackingMode: .selectOne, target: self, action: #selector(switchTarget))
    lazy var replay = NSButton(title: "Replay", target: self, action: #selector(play))
    var timer: Timer?
    var remaining = Substring()
    var dirty = true
    /// Whether the maps in the current answer have been fetched as images for the PDF.
    var snapshotting = false
    let askField = NSTextField()
    lazy var sourceControl = NSSegmentedControl(labels: ["Saved", "Live"], trackingMode: .selectOne, target: self, action: #selector(switchSource))
    var source = AnswerSource.saved
    var setup = ModelSetup.missing("")
    lazy var settingsWindow = SettingsWindow(settings: .load(.standard, environment: ProcessInfo.processInfo.environment),
                                             environment: ProcessInfo.processInfo.environment)
    /// Fresh answers per example, kept for the session so switching back costs nothing.
    var liveCache: [Int: String] = [:]
    var liveRequest: (text: String, sample: Int?)?
    var live: Task<Void, Never>?
    var liveRun: UUID?
    /// Whether the editor holds a live answer rather than an example.
    var liveAnswer = false
    /// Whether that answer is for a typed request, so no example's attached document applies.
    var liveTyped = false
    var liveError: String?
    var streaming: Bool { timer != nil || live != nil }

    override init() {
        let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text to the clipboard")
        do {
            document = try AppleDocument(functions: [Self.cartons], tools: PrintQuotes().tools + AppleTool.maps(), actions: [copy]) { [relay] event in
                relay.handle?(event)
            }
            index = try ComponentSearch(spec: document.specJSON)
        } catch { fatalError("Cannot initialize the component schema: \(error)") }
        super.init()
        relay.handle = { [weak self] event in self?.received(event) }
    }

    func scroll(_ text: NSTextView) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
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
        app.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        app.addItem(.separator())
        app.addItem(withTitle: "Quit Playground", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = app
        let edit = NSMenu(title: "Edit")
        for (title, key) in [("Undo","z"), ("Redo","Z"), ("Cut","x"), ("Copy","c"), ("Paste","v"), ("Select All","a")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(title == "Select All" ? "selectAll:" : title.lowercased() + ":"), keyEquivalent: key)
        }
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Find Example or Component…", action: #selector(focusSearch), keyEquivalent: "f").target = self
        let actions = NSMenu(title: "Playground")
        for (name, selector, key) in [("Replay or Generate", #selector(play), "r"), ("Toggle inspector", #selector(toggleInspector), "i"), ("Export PDF…", #selector(save), "s")] {
            actions.addItem(withTitle: name, action: selector, keyEquivalent: key).target = self
        }
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = actions
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = destinationsMenu()
        NSApp.mainMenu = main
        if CommandLine.arguments.contains("--light") { window.appearance = NSAppearance(named: .aqua) }
        if CommandLine.arguments.contains("--dark") { window.appearance = NSAppearance(named: .darkAqua) }
        window.title = "OpenUI Apple"
        window.toolbarStyle = .unified
        let toolbar = NSToolbar(identifier: "studio")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.minSize = NSSize(width: 840, height: 620)
        window.center()
        speeds.addItems(withTitles: ["Slow", "Normal", "Fast"])
        speeds.selectItem(at: 1)
        targets.selectedSegment = 0
        editor.delegate = self
        inspector.isEditable = false
        configureInspector()
        pdf.autoScales = true
        pdf.displayMode = .singlePageContinuous
        replay.image = NSImage(systemSymbolName: "play.fill", accessibilityDescription: nil)
        replay.imagePosition = .imageLeading
        replay.bezelStyle = .toolbar
        targets.segmentStyle = .automatic
        configureLiveControls()
        window.toolbar = toolbar
        status.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        status.textColor = .secondaryLabelColor
        let code = scroll(editor)
        let details = scroll(inspector)
        let left = inspectorPane
        let codeTitle = NSTextField(labelWithString: "OpenUI Lang")
        codeTitle.font = .systemFont(ofSize: 17)
        requestLabel.textColor = .secondaryLabelColor
        requestLabel.isSelectable = true
        hintLabel.textColor = .tertiaryLabelColor
        hintLabel.font = .systemFont(ofSize: 12)
        hintLabel.isSelectable = true
        for view in [requestLabel, hintLabel, codeTitle, code, status, componentPicker, appearancePicker, details] { left.addArrangedSubview(view) }
        left.orientation = .vertical
        left.alignment = .leading
        left.distribution = .fill
        left.spacing = 12
        left.edgeInsets = .init(top: 18, left: 16, bottom: 16, right: 16)
        func controller(_ view: NSView) -> NSViewController {
            let vc = NSViewController()
            vc.view = view
            return vc
        }
        let sidebar = NSSplitViewItem(sidebarWithViewController: controller(browser()))
        sidebar.minimumThickness = 196
        sidebar.maximumThickness = 268
        sidebar.preferredThicknessFraction = 0.2
        sidebar.canCollapse = true
        split.addSplitViewItem(sidebar)
        let center = NSSplitViewItem(viewController: controller(panel))
        center.minimumThickness = 480
        split.addSplitViewItem(center)
        inspectorItem = NSSplitViewItem(inspectorWithViewController: controller(left))
        inspectorItem.minimumThickness = 315
        inspectorItem.maximumThickness = 510
        inspectorItem.isCollapsed = true
        split.addSplitViewItem(inspectorItem)
        window.contentViewController = split
        window.setContentSize(NSSize(width: 1150, height: 776))
        window.center()
        for id in ["m51", "m16", "m104"] {
            guard let url = Bundle.module.url(forResource: id, withExtension: "jpg", subdirectory: "GalleryImages"),
                  let image = NSImage(contentsOf: url), image.isValid else {
                preconditionFailure("Missing gallery photo: \(id)")
            }
            answer.galleryImages[id] = image
        }
        answer.drawsBackground = false
        issue.textColor = .systemRed
        issue.lineBreakMode = .byTruncatingTail
        issue.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(issue)
        NSLayoutConstraint.activate([
            issue.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 30),
            issue.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -30),
            issue.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -10)
        ])
        applyButton.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(applyButton)
        compare.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(compare)
        compare.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20).isActive = true
        compare.centerYAnchor.constraint(equalTo: applyButton.centerYAnchor).isActive = true
        panel.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(updateComparison),
            name: NSView.frameDidChangeNotification, object: panel)
        NSLayoutConstraint.activate([
            applyButton.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
            applyButton.bottomAnchor.constraint(equalTo: issue.topAnchor, constant: -4)
        ])
        companion.sizingOptions = []
        targets.controlSize = .regular
        targets.sizeToFit()
        let strip = NSScrollView()
        strip.drawsBackground = false
        strip.documentView = targets
        strip.hasHorizontalScroller = true
        strip.autohidesScrollers = true
        strip.translatesAutoresizingMaskIntoConstraints = false
        let navigation: NSView
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = 20
            glass.contentView = strip
            glass.translatesAutoresizingMaskIntoConstraints = false
            navigation = glass
        } else {
            navigation = strip
        }
        panel.addSubview(navigation)
        let naturalWidth = navigation.widthAnchor.constraint(equalToConstant: targets.frame.width)
        naturalWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            navigation.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            navigation.widthAnchor.constraint(lessThanOrEqualTo: panel.widthAnchor, constant: -20),
            naturalWidth, navigation.heightAnchor.constraint(equalToConstant: targets.frame.height + 2),
            navigation.topAnchor.constraint(equalTo: panel.safeAreaLayoutGuide.topAnchor, constant: 10)
        ])
        for view in [answer, pdf, map, companion] {
            view.translatesAutoresizingMaskIntoConstraints = false
            panel.addSubview(view)
            let width = view.widthAnchor.constraint(equalTo: panel.widthAnchor, constant: -32)
            width.priority = .defaultHigh
            let normal = [view.centerXAnchor.constraint(equalTo: panel.centerXAnchor), width,
                          view.widthAnchor.constraint(lessThanOrEqualToConstant: 940)]
            if view === answer || view === pdf { fullWidth += normal }
            NSLayoutConstraint.activate(normal + [
                view.topAnchor.constraint(equalTo: navigation.bottomAnchor, constant: 12),
                view.bottomAnchor.constraint(equalTo: issue.topAnchor, constant: view === pdf ? -38 : (view === map ? -8 : 0))])
        }
        sideBySide = [
            pdf.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 16),
            pdf.trailingAnchor.constraint(equalTo: panel.centerXAnchor, constant: -4),
            answer.leadingAnchor.constraint(equalTo: panel.centerXAnchor, constant: 4),
            answer.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -16)
        ]
        NSLayoutConstraint.activate([
            requestLabel.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            hintLabel.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            code.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            appearancePicker.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            componentPicker.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            details.widthAnchor.constraint(equalTo: left.widthAnchor, constant: -32),
            details.heightAnchor.constraint(equalTo: left.heightAnchor, multiplier: 0.28)
        ])
        document.onChange = { [weak self] in self?.refresh() }
        loadExample()
        if CommandLine.arguments.contains("--examples") {
            checkSearch()
            Task {
                do { try await generateExamples() }
                catch { fatalError("Example verification failed: \(error)") }
                NSApp.terminate(nil)
            }
            return
        }
        if !CommandLine.arguments.dropFirst().contains(where: { $0.hasPrefix("--") }), let demo = Example.all.firstIndex(where: { $0.replayPatch != nil }) {
            sample = demo
            loadExample()
        }
        if let index = Destination.allCases.firstIndex(where: {
            CommandLine.arguments.contains("--" + $0.rawValue.lowercased().replacingOccurrences(of: " ", with: ""))
        }) {
            targets.selectedSegment = index
            switchTarget()
        }
        if let i = CommandLine.arguments.firstIndex(of: "--example") {
            let title = i + 1 < CommandLine.arguments.count ? CommandLine.arguments[i + 1] : ""
            guard let index = Example.all.firstIndex(where: { $0.title == title }), visibleSamples.contains(index) else {
                let names = visibleSamples.map { Example.all[$0].title }.joined(separator: ", ")
                FileHandle.standardError.write(Data("--example needs one of: \(names)\n".utf8))
                exit(1)
            }
            sample = index
            loadExample()
            selectSidebarRow()
        }
        window.makeKeyAndOrderFront(nil)
        if let i = CommandLine.arguments.firstIndex(of: "--inspect") {
            guard i+1 < CommandLine.arguments.count,
                  let row = answer.inspectableRows.first(where: { answer.inspect($0.key)?.statement == CommandLine.arguments[i+1] }) else {
                FileHandle.standardError.write(Data("--inspect needs a mounted statement name\n".utf8))
                exit(1)
            }
            inspect(row.key)
        }
        if let i = CommandLine.arguments.firstIndex(of: "--ask") {
            guard case .ready = setup else {
                if case .missing(let reason) = setup { FileHandle.standardError.write(Data("--ask needs a model. \(reason)\n".utf8)) }
                exit(1)
            }
            source = .live
            sourceControl.selectedSegment = AnswerSource.live.rawValue
            updateLiveControls()
            askField.stringValue = i + 1 < CommandLine.arguments.count ? CommandLine.arguments[i + 1] : ""
            ask()
        }
        if let i = CommandLine.arguments.firstIndex(of: "--capture"), i + 1 < CommandLine.arguments.count {
            Task {
                do {
                    guard #available(macOS 14.4, *) else { throw CocoaError(.featureUnsupported) }
                    try await capture(CommandLine.arguments[i + 1])
                    NSApp.terminate(nil)
                } catch {
                    FileHandle.standardError.write(Data("Capture failed: \(error)\n".utf8))
                    exit(1)
                }
            }
        }
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
        window.makeKey()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { discardPreview(); return true }

    @objc func loadExample() {
        leaveLiveAnswer()
        inspectedKey = nil
        appearances.removeAll()
        appliedPatch = nil
        compare.state = Example.all[sample].title == "Catering order" || Example.all[sample].title == "Workshop plan" ? .on : .off
        selectSidebarRow()
        requestLabel.stringValue = "“" + Example.all[sample].request + "”"
        hintLabel.stringValue = "Try this: " + Example.all[sample].hint
        notice = nil
        lastEvent = nil
        window.title = Example.all[sample].title
        if source == .live {
            loadLiveExample()
            return
        }
        editor.string = drafts[sample] ?? Example.all[sample].source
        editor.scrollToBeginningOfDocument(nil)
        editor.undoManager?.removeAllActions()
        apply()
    }

    @objc func restoreSample() {
        drafts.removeValue(forKey: sample)
        loadExample()
    }

    func textDidChange(_ notification: Notification) {
        appliedPatch = nil
        if !liveAnswer { drafts[sample] = editor.string }
        apply()
    }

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
        editor.isEditable = true
        updatePlayButton()
    }

    @objc func play() {
        if live != nil {
            live?.cancel()
            return
        }
        if source == .live {
            regenerate()
            return
        }
        guard !editor.string.isEmpty else { return }
        if timer != nil {
            document.push(String(remaining))
            finishReplay()
            return
        }
        let example = Example.all[sample]
        patch = editor.string == example.source ? example.replayPatch : nil
        notice = nil
        appliedPatch = nil
        remaining = editor.string[...]
        editor.isEditable = false
        updatePlayButton()
        timer = Timer.scheduledTimer(timeInterval: 0.04, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        document.reset()
        if patch != nil, let input = remaining.range(of: " = Input("),
           let boundary = remaining[input.upperBound...].firstIndex(of: "\n") {
            // Deliver the complete editable field in one chunk, before any calculations.
            let first = remaining[...boundary]
            remaining = remaining.dropFirst(first.count)
            document.push(String(first))
            if destination == .app { focusQuantity(in: answer) }
            return
        }
        // Skip the empty frames before the first visible component.
        while timer != nil && document.nodes.isEmpty && remaining.count > 0 && editor.string.count - remaining.count < 512 {
            tick()
        }
    }

    @objc func tick() {
        let chunk = remaining.prefix([5, 14, 38][speeds.indexOfSelectedItem])
        remaining = remaining.dropFirst(chunk.count)
        document.push(String(chunk))
        if remaining.isEmpty { finishReplay() }
    }

    private func focusQuantity(in view: NSView) {
        if let field = view as? NSTextField, field.isEditable {
            window.makeFirstResponder(field)
            field.selectText(nil)
            return
        }
        for child in view.subviews { focusQuantity(in: child) }
    }

    private func finishReplay() {
        stop()
        document.finish()
        if let patch {
            appliedPatch = patch
            notice = "Saved follow-up · " + patch + "  ·  Your quantity stays in place."
            document.applyPatch(patch)
            self.patch = nil
        }
    }

    func refresh() {
        dirty = true
        issue.stringValue = !streaming ? liveError ?? document.errors.first ?? "" : "Streaming  ·  \(document.nodes.count) components"
        issue.textColor = !streaming ? .systemRed : .secondaryLabelColor
        if let id = document.toolFailures.keys.sorted().first, let problem = document.toolFailures[id] {
            issue.stringValue = id + " — " + problem
        } else if !document.pendingTools.isEmpty {
            issue.textColor = .secondaryLabelColor
            issue.stringValue = "Running " + document.pendingTools.sorted().joined(separator: ", ") + "…"
        }
        issue.toolTip = issue.stringValue
        answer.display(document)

        updatePlayButton()
        window.toolbar?.validateVisibleItems()
        status.stringValue = "\(!streaming ? "Ready" : "Streaming")   ·   \(document.nodes.count) nodes   ·   \(document.errors.count) diagnostics"
        renderInspector()
        displayTarget()
    }

    func selectSidebarRow() {
        guard let row = visibleSamples.firstIndex(of: sample) else { return }
        sampleList.selectRowIndexes([row], byExtendingSelection: false)
        sampleList.scrollRowToVisible(row)
    }

    @objc func switchTarget() {
        guard Destination.allCases.indices.contains(targets.selectedSegment) else { return }
        let next = Destination.allCases[targets.selectedSegment]
        selections[destination] = sample
        destination = next
        search.stringValue = ""
        sectionLabel.stringValue = next.section
        visibleSamples = next.samples
        // A custom map entered in the source inspector can be opened directly.
        if ((next == .map && document.hasMap) || (next == .widget && !document.widgetMetricLabels.isEmpty)) && !visibleSamples.contains(sample) {
            visibleSamples.append(sample)
        }
        availableSamples = visibleSamples
        updateSearchMenu()
        updatingSidebar = true
        sampleList.reloadData()
        updatingSidebar = false
        if visibleSamples.contains(sample) {
            selectSidebarRow()
            displayTarget()
            return
        }
        guard let first = visibleSamples.first else { return }
        let preferred = next == .activity ? visibleSamples.first { Example.all[$0].title == "Delivery run" } : nil
        let previous = selections[next] ?? preferred ?? first
        sample = visibleSamples.contains(previous) ? previous : first
        loadExample()
    }

    func displayTarget() {
        pdf.isHidden = destination != .pdf
        map.isHidden = destination != .map
        companion.isHidden = [.app, .pdf, .map].contains(destination)
        if destination != .preview { discardPreview() }
        if !map.isHidden { map.display(document) }
        if !companion.isHidden && !canExport {
            companion.rootView = AnyView(Text(streaming || !document.pendingTools.isEmpty ? "Receiving answer…" : "Check the answer in the inspector."))
        }
        if !streaming && liveError == nil && document.errors.isEmpty && document.toolFailures.isEmpty && document.pendingTools.isEmpty {
            issue.textColor = .secondaryLabelColor
            switch destination {
            case .app: issue.stringValue = notice ?? ""
            case .event, .activity, .widget, .chart, .preview:
                issue.stringValue = ""
                if canExport && (destination != .preview || !dirty) { showDestination() }
            case .pdf:
                issue.stringValue = Example.all[sample].attachment != nil && !liveTyped
                    ? "The lease with the answer’s highlights. Hover a mark or open a note to read it."
                    : "Edit the shaded fields, then choose Apply Changes to refresh the PDF."
            case .map:
                issue.stringValue = document.hasMap
                    ? "Routes follow Apple Maps directions. Select a pin or zoom in. Needs internet."
                    : "Add a Map or Route with valid coordinates in the inspector."
            }
            issue.toolTip = issue.stringValue
        }
        if (!pdf.isHidden || destination == .preview) && dirty {
            do {
                if let attachment = Example.all[sample].attachment, drafts[sample] == nil, !liveTyped {
                    // Print the reviewed document, then mark the answer's quotes in it.
                    let original = try AppleDocument()
                    original.push(attachment)
                    original.finish()
                    let reviewed = try original.pdf()
                    let missing = document.annotate(reviewed)
                    form = nil
                    pdf.document = reviewed
                    if !missing.isEmpty {
                        issue.stringValue = missing.map(\.message).joined(separator: "  ·  ")
                        issue.textColor = .systemRed
                    }
                } else {
                    form = try document.makeForm()
                    pdf.document = form?.pdf
                    pdf.document?.pagesAllowEditing(!streaming)
                }
                dirty = false
            } catch { form = nil; pdf.document = nil; NSApp.presentError(error) }
            printMaps()
            if destination == .preview && !snapshotting { showDestination() }
        }
        applyButton.isHidden = pdf.isHidden || (form?.fieldCount ?? 0) == 0
        applyButton.isEnabled = !streaming && document.pendingTools.isEmpty
        updateComparison()
    }

    @objc private func updateComparison() {
        guard let panel = pdf.superview, !sideBySide.isEmpty else { return }
        compare.isHidden = destination != .pdf || applyButton.isHidden
        compare.isEnabled = panel.bounds.width >= 840
        compare.toolTip = compare.isEnabled ? nil : "Widen the window or close the inspector to compare."
        let show = !compare.isHidden && compare.isEnabled && compare.state == .on
        answer.isHidden = destination != .app && !show
        if sideBySide[0].isActive != show {
            NSLayoutConstraint.deactivate(show ? fullWidth : sideBySide)
            NSLayoutConstraint.activate(show ? sideBySide : fullWidth)
        }
    }

    /// Fetches the answer's maps as images once its directions have arrived, then reprints the PDF.
    func printMaps() {
        guard document.hasMap, !snapshotting, !streaming, document.pendingTools.isEmpty, document.toolFailures.isEmpty else { return }
        snapshotting = true
        Task {
            defer {
                snapshotting = false
                window.toolbar?.validateVisibleItems()
                if destination == .preview { showDestination() }
            }
            do {
                let shown = sample
                guard try await document.snapshotMaps() > 0, sample == shown else { return }
                dirty = true
                displayTarget()
            } catch {
                issue.stringValue = "Map image unavailable: " + error.localizedDescription
                issue.textColor = .systemRed
            }
        }
    }

    @objc func applyForm() { _ = commitPDFEdits() }

    private func commitPDFEdits() -> Bool {
        guard let form, !applyButton.isHidden, applyButton.isEnabled, window.makeFirstResponder(nil) else { return false }
        do {
            let page = pdf.currentPage.map { form.pdf.index(for: $0) }
            try form.apply()
            if let page, let updated = pdf.document?.page(at: page) { pdf.go(to: updated) }
            issue.textColor = .secondaryLabelColor
            issue.stringValue = "Changes applied to the PDF and AppKit."
            issue.toolTip = issue.stringValue
            return true
        } catch {
            issue.stringValue = error.localizedDescription
            issue.toolTip = issue.stringValue
            issue.textColor = .systemRed
            return false
        }
    }

    @objc func save() {
        guard canExport else { return }
        if destination == .pdf && !applyButton.isHidden && !commitPDFEdits() { return }
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.pdf]
        dialog.nameFieldStringValue = "Answer.pdf"
        guard dialog.runModal() == .OK, let url = dialog.url else { return }
        do {
            let output: PDFDocument
            if !dirty, let preview = pdf.document { output = preview }
            else { output = try document.pdf() }
            try AnswerPDF(output, filename: url.lastPathComponent).write(to: url)
        } catch { NSApp.presentError(error) }
    }
}

extension Studio {
    /// Only the explicit action payload is offered to the model. Never append the full form or source.
    func reviewFollowUp(_ message: String, context: String?) {
        guard case .ready(let connection) = setup else {
            notice = "Follow-up ready. Configure a model in Settings to send it."
            return
        }
        let alert = NSAlert()
        alert.messageText = "Review follow-up"
        alert.informativeText = "Edit the request before sending it to " + connection.label + ". A new answer will replace this one."
        let review = NSTextView.scrollableTextView()
        review.frame = NSRect(x: 0, y: 0, width: 430, height: 180)
        guard let field = review.documentView as? NSTextView else { preconditionFailure("Missing request editor") }
        field.isRichText = false
        field.font = .systemFont(ofSize: 14)
        field.textContainerInset = NSSize(width: 8, height: 8)
        field.string = message + (context.map { "\n\nCurrent choices (JSON)\n" + $0 } ?? "")
        alert.accessoryView = review
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Send")
        alert.beginSheetModal(for: window) { [weak self] result in
            guard result == .alertSecondButtonReturn, let self else { return }
            let request = field.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !request.isEmpty else { return }
            self.source = .live
            self.sourceControl.selectedSegment = AnswerSource.live.rawValue
            self.updateLiveControls()
            self.askField.stringValue = ""
            self.generate(request, for: nil)
        }
    }

    /// The playground handles clipboard and follow-up requests. Links stay in the inspector.
    func received(_ event: HostAction) {
        switch event.request {
        case .custom("CopyToClipboard", let params):
            let text = (try? JSONDecoder().decode([String: String].self, from: Data(params.utf8)))?["text"] ?? ""
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            notice = "Copied to the clipboard: " + text
        case .custom(let name, _):
            notice = "Received @" + name
        case .continueConversation(let message, let context):
            reviewFollowUp(message, context: context)
        case .openURL(let url):
            notice = "Your app would open " + (url.host ?? url.absoluteString)
        }
        let object = try? JSONSerialization.jsonObject(with: Data(event.json.utf8))
        lastEvent = object.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) }
            .map { String(decoding: $0, as: UTF8.self) } ?? event.json
        if inspectorItem.isCollapsed { inspectorItem.animator().isCollapsed = false }
        refresh()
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

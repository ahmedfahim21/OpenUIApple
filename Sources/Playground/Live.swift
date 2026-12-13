import AppKit
import OpenUIApple

/// The model the playground streams from, resolved from Settings and the environment.
enum ModelSetup {
    case ready(Connection)
    case missing(String)

    struct Connection {
        let client: ChatCompletions
        let usesCloud: Bool
        let label: String

        /// OpenUI Cloud gets its configuration block; any other provider gets the plain prompt.
        @MainActor func system(for document: AppleDocument) -> String { usesCloud ? document.cloudPrompt : document.prompt }
    }
}

/// Saved replays the recorded answers. Live asks the model afresh for each example or request.
enum AnswerSource: Int { case saved, live }

extension Studio {
    func configureLiveControls() {
        sourceControl.selectedSegment = AnswerSource.saved.rawValue
        sourceControl.setToolTip("Replay the recorded answer", forSegment: 0)
        sourceControl.setToolTip("Generate a fresh answer from your model", forSegment: 1)
        askField.bezelStyle = .roundedBezel
        askField.lineBreakMode = .byTruncatingTail
        askField.usesSingleLineMode = true
        askField.target = self
        askField.action = #selector(ask)
        askField.widthAnchor.constraint(equalToConstant: 240).isActive = true
        settingsWindow.onChange = { [weak self] in self?.modelChanged() }
        modelChanged()
    }

    /// Settings changed: re-resolve the model, and leave Live if it can no longer run.
    func modelChanged() {
        setup = settingsWindow.settings.setup(environment: ProcessInfo.processInfo.environment)
        if case .missing = setup, source == .live {
            live?.cancel()
            source = .saved
            sourceControl.selectedSegment = AnswerSource.saved.rawValue
            loadExample()
        }
        updateLiveControls()
    }

    func updateLiveControls() {
        let isLive = source == .live
        askField.isEnabled = isLive
        switch (isLive, setup) {
        case (true, .ready(let connection)):
            askField.placeholderString = "Ask " + connection.label.components(separatedBy: " · ").last!
            askField.toolTip = "Type a request for " + connection.label + "."
        case (false, .ready):
            askField.placeholderString = "Switch to Live to ask your model"
            askField.toolTip = nil
        case (_, .missing(let reason)):
            askField.placeholderString = "Live needs a model in Settings"
            askField.toolTip = reason
        }
        speeds.isEnabled = !isLive
        updatePlayButton()
    }

    func updatePlayButton() {
        let (title, symbol): (String, String)
        if live != nil { (title, symbol) = ("Stop", "stop.fill") }
        else if source == .live { (title, symbol) = ("Generate", "sparkles") }
        else if timer != nil { (title, symbol) = ("Finish", "forward.end.fill") }
        else { (title, symbol) = ("Replay", "play.fill") }
        replay.title = title
        replay.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        replay.isEnabled = live != nil || (source == .live ? setupIsReady : !editor.string.isEmpty)
        replay.toolTip = source == .live ? "Generate a fresh answer (Command-R)" : "Replay or finish the stream (Command-R)"
    }

    var setupIsReady: Bool {
        if case .ready = setup { return true }
        return false
    }

    @objc func switchSource() {
        let wanted = AnswerSource(rawValue: sourceControl.selectedSegment) ?? .saved
        guard wanted != source else { return }
        if wanted == .live, case .missing(let reason) = setup {
            sourceControl.selectedSegment = AnswerSource.saved.rawValue
            settingsWindow.present(reason: reason + " Then switch to Live.")
            return
        }
        live?.cancel()
        source = wanted
        updateLiveControls()
        loadExample()
    }

    @objc func openSettings() { settingsWindow.present() }

    /// Shows the example's last fresh answer, or generates one.
    func loadLiveExample() {
        liveAnswer = true
        if let cached = liveCache[sample] {
            hintLabel.stringValue = "Generated earlier this session. Press Generate for a new answer."
            editor.string = cached
            apply()
        } else {
            generate(Example.all[sample].request, for: sample)
        }
        liveTyped = false
    }

    /// A typed request is always fresh. An empty field regenerates what is on screen.
    @objc func ask() {
        let typed = askField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if typed.isEmpty { regenerate() } else { generate(typed, for: nil) }
    }

    func regenerate() {
        if let request = liveRequest, request.sample == nil { generate(request.text, for: nil) }
        else { generate(Example.all[sample].request, for: sample) }
    }

    /// Streams a fresh answer into the same document, so every tab shows it as it arrives.
    func generate(_ request: String, for example: Int?) {
        guard case .ready(let connection) = setup else { return }
        live?.cancel()
        stop()
        let run = UUID()
        liveRun = run
        liveRequest = (request, example)
        liveAnswer = true
        liveTyped = example == nil
        liveError = nil
        notice = nil
        lastEvent = nil
        let title = String(request.prefix(while: { !$0.isNewline }).prefix(160))
        requestLabel.stringValue = "“" + title + "”"
        hintLabel.stringValue = "Generating with " + connection.label + "…"
        window.title = example.map { Example.all[$0].title } ?? title
        if example == nil {
            // A typed request is not the selected example.
            updatingSidebar = true
            sampleList.allowsEmptySelection = true
            sampleList.deselectAll(nil)
            updatingSidebar = false
        }
        editor.string = ""
        editor.isEditable = false
        document.reset()
        let started = Date()
        // An example carries the facts its saved answer used; a typed request goes as written.
        let stream = connection.client.stream(system: connection.system(for: document), user: example.map { Example.all[$0].message } ?? request)
        live = Task { [weak self] in
            var failure: Error?
            do {
                for try await chunk in stream {
                    guard let self, self.liveRun == run else { return }
                    self.editor.textStorage?.append(NSAttributedString(string: chunk, attributes: self.editor.typingAttributes))
                    self.highlight()
                    self.document.push(chunk)
                }
            } catch { failure = error }
            guard let self, self.liveRun == run else { return }
            let stopped = Task.isCancelled
            self.live = nil
            self.editor.isEditable = true
            self.document.finish()
            if stopped {
                self.hintLabel.stringValue = "Stopped. The partial answer stays on screen."
            } else if let failure {
                // A refused key or a cut-off answer is shown as is, never replaced by the saved answer.
                self.liveError = "Model: " + failure.localizedDescription
                self.hintLabel.stringValue = "The model did not finish. Press Generate to try again."
                FileHandle.standardError.write(Data("Live answer failed: \(failure)\n".utf8))
            } else {
                if let example { self.liveCache[example] = self.editor.string }
                self.hintLabel.stringValue = String(format: "Fresh answer from %@ in %.1f s. Press Generate for another.", connection.label, Date().timeIntervalSince(started))
            }
            self.refresh()
        }
        refresh()
    }

    /// Stops any generation before another answer is shown.
    func leaveLiveAnswer() {
        live?.cancel()
        live = nil
        liveRun = nil
        liveRequest = nil
        liveAnswer = false
        liveTyped = false
        liveError = nil
        sampleList.allowsEmptySelection = false
    }
}

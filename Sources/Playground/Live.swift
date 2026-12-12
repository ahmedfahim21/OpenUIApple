import AppKit
import OpenUIApple

/// The model the playground streams from, read from environment variables at launch. Keys never live in the repository.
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

    static let help = "Set THESYS_API_KEY for OpenUI Cloud, or OPENAI_API_KEY or OPENAI_BASE_URL for another OpenAI-compatible provider, then relaunch."

    /// OpenUI Cloud wins when its key is set, as in OpenUI's own examples. Otherwise an OpenAI-compatible endpoint.
    static func from(_ environment: [String: String]) -> ModelSetup {
        func value(_ name: String) -> String? {
            environment[name].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        }
        if let key = value("THESYS_API_KEY") {
            let model = value("OPENUI_MODEL") ?? "openai/gpt-5.5"
            return .ready(Connection(client: .openUICloud(apiKey: key, model: model), usesCloud: true, label: "OpenUI Cloud · " + model))
        }
        let key = value("OPENAI_API_KEY"), base = value("OPENAI_BASE_URL")
        guard key != nil || base != nil else { return .missing(help) }
        guard let url = URL(string: base ?? "https://api.openai.com/v1"), url.scheme == "https" || url.scheme == "http", url.host() != nil else {
            return .missing("OPENAI_BASE_URL must be an http or https URL, such as http://localhost:11434/v1.")
        }
        guard let model = value("OPENAI_MODEL") ?? (base == nil ? "gpt-4.1-mini" : nil) else {
            return .missing("Set OPENAI_MODEL to the model your server at \(url.host() ?? "") runs, then relaunch.")
        }
        return .ready(Connection(client: ChatCompletions(baseURL: url, model: model, apiKey: key), usesCloud: false,
                                 label: (url.host() ?? "") + " · " + model))
    }
}

extension Studio {
    func configureAskField() {
        askField.bezelStyle = .roundedBezel
        askField.lineBreakMode = .byTruncatingTail
        askField.usesSingleLineMode = true
        askField.target = self
        askField.action = #selector(ask)
        askField.widthAnchor.constraint(equalToConstant: 260).isActive = true
        switch setup {
        case .ready(let connection):
            askField.placeholderString = "Ask a model, or press Return for this example"
            askField.toolTip = "Streams from " + connection.label + ". An empty field sends the selected example’s request."
        case .missing(let reason):
            askField.isEnabled = false
            askField.placeholderString = "Ask a model: set THESYS_API_KEY"
            askField.toolTip = reason
        }
    }

    /// Streams a live answer into the same document, so every tab shows it as it arrives.
    @objc func ask() {
        guard case .ready(let connection) = setup else { return }
        let typed = askField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let request = typed.isEmpty ? Example.all[sample].request : typed
        live?.cancel()
        stop()
        let run = UUID()
        liveRun = run
        liveAnswer = true
        liveError = nil
        notice = nil
        lastEvent = nil
        requestLabel.stringValue = "“" + request + "”"
        hintLabel.stringValue = "Live answer from " + connection.label + ". Command-R replays it at the chosen speed. Pick an example to leave it."
        window.title = request
        // The answer is no longer the selected example.
        updatingSidebar = true
        sampleList.allowsEmptySelection = true
        sampleList.deselectAll(nil)
        updatingSidebar = false
        editor.string = ""
        editor.isEditable = false
        document.reset()
        let stream = connection.client.stream(system: connection.system(for: document), user: request)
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
            self.replay.title = "Replay"
            self.document.finish()
            if stopped {
                self.notice = "Stopped. The partial answer stays on screen."
            } else if let failure {
                // A refused key or a cut-off answer is shown as is, never replaced by a sample.
                self.liveError = "Model: " + failure.localizedDescription
                FileHandle.standardError.write(Data("Live answer failed: \(failure)\n".utf8))
            }
            self.refresh()
        }
        replay.title = "Stop"
        refresh()
    }

    /// Leaves the live answer, for example when an example is picked.
    func leaveLiveAnswer() {
        live?.cancel()
        live = nil
        liveRun = nil
        liveAnswer = false
        liveError = nil
        sampleList.allowsEmptySelection = false
    }
}

import AppKit
import OpenUIApple
import Security

/// Provider keys live in the login Keychain, never in defaults or the repository.
enum Keychain {
    static let service = "OpenUIApple Playground"

    struct Failure: Error, LocalizedError {
        let status: OSStatus
        var errorDescription: String? { (SecCopyErrorMessageString(status, nil) as String?) ?? "Keychain error \(status)" }
    }

    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    static func read(_ account: String) throws -> String? {
        var query = query(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data else { throw Failure(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    static func save(_ value: String, account: String) throws {
        try remove(account)
        var item = query(account)
        item[kSecValueData as String] = Data(value.utf8)
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    static func remove(_ account: String) throws {
        let status = SecItemDelete(query(account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}

/// What the Settings window edits. Empty fields fall back to environment variables, then to defaults.
struct ModelSettings: Equatable {
    enum Provider: String, CaseIterable {
        case cloud, compatible
        var title: String { self == .cloud ? "OpenUI Cloud" : "OpenAI-compatible" }
        var keyVariable: String { self == .cloud ? "THESYS_API_KEY" : "OPENAI_API_KEY" }
    }

    var provider: Provider
    var baseURL: String
    var model: String

    private static let keys = (provider: "modelProvider", baseURL: "modelBaseURL", model: "modelName")

    /// Before anything is saved, the environment picks the provider, as OpenUI's examples do.
    static func load(_ defaults: UserDefaults, environment: [String: String]) -> ModelSettings {
        if let raw = defaults.string(forKey: keys.provider), let provider = Provider(rawValue: raw) {
            return ModelSettings(provider: provider, baseURL: defaults.string(forKey: keys.baseURL) ?? "", model: defaults.string(forKey: keys.model) ?? "")
        }
        let compatible = value("THESYS_API_KEY", environment) == nil
            && (value("OPENAI_API_KEY", environment) != nil || value("OPENAI_BASE_URL", environment) != nil)
        return ModelSettings(provider: compatible ? .compatible : .cloud, baseURL: "", model: "")
    }

    func save(_ defaults: UserDefaults) {
        defaults.set(provider.rawValue, forKey: Self.keys.provider)
        defaults.set(baseURL, forKey: Self.keys.baseURL)
        defaults.set(model, forKey: Self.keys.model)
    }

    static func value(_ name: String, _ environment: [String: String]) -> String? {
        environment[name].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    private static func trimmed(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    var defaultModel: String { provider == .cloud ? "openai/gpt-5.5" : "gpt-4.1-mini" }
    static let defaultEndpoint = "https://api.openai.com/v1"

    /// Resolves the connection. A Keychain failure is reported, not treated as a missing key.
    func setup(environment: [String: String]) -> ModelSetup {
        let saved: String?
        do { saved = try Keychain.read(provider.rawValue) } catch { return .missing("Keychain: " + error.localizedDescription) }
        let key = saved ?? Self.value(provider.keyVariable, environment)
        switch provider {
        case .cloud:
            guard let key else { return .missing("Add your OpenUI Cloud key in Settings.") }
            let model = Self.trimmed(model) ?? Self.value("OPENUI_MODEL", environment) ?? defaultModel
            // Like OpenUI's own examples, THESYS_API_BASE_URL names the Gateway origin; the API lives under /v1.
            guard let origin = Self.value("THESYS_API_BASE_URL", environment) else {
                return .ready(.init(client: .openUICloud(apiKey: key, model: model), usesCloud: true, label: "OpenUI Cloud · " + model))
            }
            guard var url = URL(string: origin), url.scheme == "https" || url.scheme == "http", let host = url.host() else {
                return .missing("THESYS_API_BASE_URL must be an http or https origin, such as https://api.thesys.dev.")
            }
            if url.lastPathComponent != "v1" { url = url.appending(path: "v1") }
            return .ready(.init(client: ChatCompletions(baseURL: url, model: model, apiKey: key), usesCloud: true,
                                label: "OpenUI Cloud at " + host + " · " + model))
        case .compatible:
            let base = Self.trimmed(baseURL) ?? Self.value("OPENAI_BASE_URL", environment)
            guard let url = URL(string: base ?? Self.defaultEndpoint), url.scheme == "https" || url.scheme == "http", let host = url.host() else {
                return .missing("The endpoint must be an http or https URL, such as http://localhost:11434/v1.")
            }
            if base == nil && key == nil { return .missing("Add your OpenAI key in Settings, or enter the endpoint of a local server.") }
            guard let model = Self.trimmed(model) ?? Self.value("OPENAI_MODEL", environment) ?? (base == nil ? defaultModel : nil) else {
                return .missing("Enter the model that \(host) runs in Settings.")
            }
            return .ready(.init(client: ChatCompletions(baseURL: url, model: model, apiKey: key), usesCloud: false, label: host + " · " + model))
        }
    }
}

/// Model settings, applied as you edit, like macOS Settings.
@MainActor
final class SettingsWindow: NSWindowController, NSWindowDelegate {
    var onChange: () -> Void = {}
    private(set) var settings: ModelSettings
    let environment: [String: String]

    private let provider = NSPopUpButton()
    private let endpoint = NSTextField()
    private let model = NSTextField()
    private let key = NSSecureTextField()
    private let keyNote = NSTextField(wrappingLabelWithString: "")
    private let status = NSTextField(wrappingLabelWithString: "")
    private lazy var getKey = NSButton(title: "Get an OpenUI Cloud key", target: self, action: #selector(openConsole))
    private lazy var removeKey = NSButton(title: "Remove Saved Key", target: self, action: #selector(forgetKey))
    private lazy var test = NSButton(title: "Test Connection", target: self, action: #selector(testConnection))
    private let spinner = NSProgressIndicator()
    private let grid = NSGridView()
    private var testing: Task<Void, Never>?

    init(settings: ModelSettings, environment: [String: String]) {
        self.settings = settings
        self.environment = environment
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 300), styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.title = "Model Settings"
        super.init(window: window)
        window.delegate = self
        build()
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("Built in code") }

    private func label(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        return label
    }

    private func build() {
        provider.addItems(withTitles: ModelSettings.Provider.allCases.map(\.title))
        provider.target = self
        provider.action = #selector(edited)
        for field in [endpoint, model, key] as [NSTextField] {
            field.target = self
            field.action = #selector(edited)
            (field.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = true
            field.widthAnchor.constraint(equalToConstant: 300).isActive = true
        }
        key.placeholderString = "Paste a key"
        for note in [keyNote, status] {
            note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            note.textColor = .secondaryLabelColor
            note.preferredMaxLayoutWidth = 300
        }
        getKey.isBordered = false
        getKey.contentTintColor = .linkColor
        getKey.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        removeKey.controlSize = .small
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false

        let keyLinks = NSStackView(views: [getKey, removeKey])
        keyLinks.spacing = 12
        let testRow = NSStackView(views: [test, spinner])
        testRow.spacing = 8
        let rows: [[NSView]] = [
            [label("Provider:"), provider],
            [label("Endpoint:"), endpoint],
            [label("Model:"), model],
            [label("API key:"), key],
            [NSGridCell.emptyContentView, keyNote],
            [NSGridCell.emptyContentView, keyLinks],
            [NSGridCell.emptyContentView, testRow],
            [NSGridCell.emptyContentView, status],
        ]
        for row in rows { grid.addRow(with: row) }
        grid.rowSpacing = 10
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.row(at: 4).topPadding = -4
        grid.row(at: 6).topPadding = 8
        grid.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -28),
            grid.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24),
        ])
        window?.contentView = content
    }

    var savedKey: Result<String?, Error> { Result { try Keychain.read(settings.provider.rawValue) } }

    /// Shows the fields that apply to the provider, and where the key and connection come from.
    private func refresh() {
        let cloud = settings.provider == .cloud
        provider.selectItem(at: ModelSettings.Provider.allCases.firstIndex(of: settings.provider) ?? 0)
        grid.row(at: 1).isHidden = cloud
        endpoint.stringValue = settings.baseURL
        endpoint.placeholderString = ModelSettings.value("OPENAI_BASE_URL", environment) ?? ModelSettings.defaultEndpoint
        model.stringValue = settings.model
        model.placeholderString = ModelSettings.value(cloud ? "OPENUI_MODEL" : "OPENAI_MODEL", environment) ?? settings.defaultModel
        getKey.isHidden = !cloud
        switch savedKey {
        case .success(.some):
            keyNote.stringValue = "A key is saved in your Keychain. Paste a new one to replace it."
            removeKey.isHidden = false
        case .success(.none):
            removeKey.isHidden = true
            keyNote.stringValue = ModelSettings.value(settings.provider.keyVariable, environment) != nil
                ? "Using \(settings.provider.keyVariable) from the environment. A key pasted here is saved in your Keychain and wins."
                : cloud ? "Saved in your Keychain, never in the repository." : "Saved in your Keychain. A local server such as Ollama needs no key."
        case .failure(let error):
            removeKey.isHidden = true
            keyNote.stringValue = "Keychain: " + error.localizedDescription
        }
        grid.row(at: 5).isHidden = getKey.isHidden && removeKey.isHidden
        switch settings.setup(environment: environment) {
        case .ready(let connection):
            status.stringValue = "Live answers use " + connection.label + "."
            status.textColor = .secondaryLabelColor
            test.isEnabled = testing == nil
        case .missing(let reason):
            status.stringValue = reason.replacingOccurrences(of: " in Settings", with: "")
            status.textColor = .systemOrange
            test.isEnabled = false
        }
        fitWindow()
    }

    /// The window is as tall as the rows the provider shows.
    private func fitWindow() {
        guard let window, let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        window.setContentSize(content.fittingSize)
    }

    @objc private func edited() {
        let before = settings
        let chosen = ModelSettings.Provider.allCases[max(provider.indexOfSelectedItem, 0)]
        if chosen != settings.provider {
            // Each provider keeps its own endpoint and model; start the new one from its defaults.
            settings = ModelSettings(provider: chosen, baseURL: "", model: "")
        } else {
            settings.baseURL = endpoint.stringValue
            settings.model = model.stringValue
        }
        let pasted = key.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        // Leaving a field untouched saves nothing, so the environment keeps choosing until you edit.
        guard settings != before || !pasted.isEmpty else { return }
        if !pasted.isEmpty {
            do {
                try Keychain.save(pasted, account: settings.provider.rawValue)
                key.stringValue = ""
            } catch {
                status.stringValue = "Could not save the key: " + error.localizedDescription
                status.textColor = .systemRed
                return
            }
        }
        settings.save(.standard)
        refresh()
        onChange()
    }

    @objc private func forgetKey() {
        do { try Keychain.remove(settings.provider.rawValue) } catch {
            status.stringValue = "Could not remove the key: " + error.localizedDescription
            status.textColor = .systemRed
            return
        }
        refresh()
        onChange()
    }

    @objc private func openConsole() {
        guard let url = URL(string: "https://console.thesys.dev/keys") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Sends a one-line request and reports how long the first words took.
    @objc private func testConnection() {
        guard case .ready(let connection) = settings.setup(environment: environment) else { return }
        test.isEnabled = false
        spinner.startAnimation(nil)
        status.stringValue = "Asking " + connection.label + "…"
        status.textColor = .secondaryLabelColor
        let start = Date()
        let stream = connection.client.stream(system: "Reply with the single word OK.", user: "Connection test")
        testing = Task { [weak self] in
            var outcome: Result<Void, Error> = .success(())
            do {
                for try await _ in stream { break }
            } catch { outcome = .failure(error) }
            guard let self else { return }
            self.testing = nil
            self.spinner.stopAnimation(nil)
            self.refresh()
            switch outcome {
            case .success:
                self.status.stringValue = String(format: "Connected to %@. First words in %.1f s.", connection.label, Date().timeIntervalSince(start))
                self.status.textColor = .systemGreen
            case .failure(let error):
                self.status.stringValue = error.localizedDescription
                self.status.textColor = .systemRed
            }
        }
    }

    /// Shows the window, optionally explaining why it opened.
    func present(reason: String? = nil) {
        refresh()
        if let reason {
            status.stringValue = reason.replacingOccurrences(of: " in Settings", with: "")
            status.textColor = .systemOrange
            fitWindow()
        }
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Commit a field still being edited.
        window?.makeFirstResponder(nil)
        testing?.cancel()
    }
}

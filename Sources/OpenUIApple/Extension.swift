import AppKit
import OpenUILang

/// An event the embedding app can review after a button press, in the shape the OpenUI Lang 1.0 spec gives hosts.
///
/// Attach a handler with ``AppleDocument/init(components:tools:actions:onAction:)``. The renderer
/// never opens a URL, sends a message or runs a custom action itself. The host decides what is appropriate.
///
/// Each event carries the form state as of when its action ran. Inside a `Form` with a name,
/// ``formName`` is that name and ``formStateJSON`` holds its unbound fields. Outside a form, the state
/// holds the page's `$variables` and page-level fields. Forward ``json`` unchanged to a backend that
/// expects the spec's event object.
///
/// ```swift
/// let document = try AppleDocument(components: [], tools: [], actions: []) { event in
///     if case .openURL(let address) = event.request {
///         print("Requested host", address.host ?? "unknown")
///     }
/// }
/// ```
public struct HostAction: Equatable, Sendable {
    /// What the button asked the host to do.
    public enum Request: Equatable, Sendable {
        /// A follow-up request with optional context serialized as JSON.
        ///
        /// Use the message as the proposed next turn. A travel planner could request nearby places once a person chooses a destination. Show the proposed message to the user when appropriate.
        ///
        /// Treat the context as untrusted input. Decode only the fields your server accepts and keep unrelated form data local. The host controls when to start the next stream.
        case continueConversation(message: String, contextJSON: String?)
        /// An HTTPS URL with a host. Check your domain allowlist before opening it.
        ///
        /// A booking button might propose an HTTPS reservation page. Inspect the exact host, path and parameters before presenting it. Decide whether the action needs confirmation.
        ///
        /// The document rejects insecure destinations and URLs containing credentials. A permitted scheme alone does not establish trust.
        case openURL(URL)
        /// A custom action registered with ``CustomAction``, with its arguments keyed by parameter name.
        ///
        /// The document only emits actions you registered. Validate the parameters again before acting on them.
        case custom(name: String, paramsJSON: String)
    }

    /// What the button asked the host to do.
    public let request: Request
    /// The name of the nearest enclosing `Form`, or `nil` outside a named form.
    public let formName: String?
    /// The form state when the action ran, as JSON.
    ///
    /// Inside a form: `{"contact": {"email": {"value": "a@b.co", "componentType": "input"}}}`.
    /// Outside a form: page `$variables` with plain values plus page-level fields, for example
    /// `{"$note": "new", "note": {"value": "rush", "componentType": "input"}}`.
    public let formStateJSON: String
    /// The complete event as the spec's host event object: `type`, `humanFriendlyMessage`, `params`, `formName` and `formState`.
    public let json: String

    init(_ request: Request, formName: String?, formState: PropValue) {
        self.request = request
        self.formName = formName
        formStateJSON = formState.json().string
        var pairs: [(String, PropValue)]
        switch request {
        case .continueConversation(let message, let context):
            pairs = [("type", .string("continue_conversation")), ("humanFriendlyMessage", .string(message))]
            if let context, let value = try? PropValue(json: LangText(context)) {
                pairs.append(("params", .record([("context", value)])))
            }
        case .openURL(let url):
            pairs = [("type", .string("open_url")), ("humanFriendlyMessage", .string("")),
                     ("params", .record([("url", .string(url.absoluteString))]))]
        case .custom(let name, let params):
            pairs = [("type", .string(name)), ("humanFriendlyMessage", .string("")),
                     ("params", (try? PropValue(json: LangText(params))) ?? .record([]))]
        }
        if let formName { pairs.append(("formName", .string(formName))) }
        pairs.append(("formState", formState))
        json = PropValue.record(pairs).json().string
    }
}

/// A host action the model may attach to a button, such as `@CopyToClipboard(text)`.
///
/// Register custom actions with ``AppleDocument/init(components:tools:actions:onAction:)``. The prompt
/// lists them, the parser accepts them and a button press sends ``HostAction/Request/custom(name:paramsJSON:)``
/// to your handler. A document without a handler rejects every custom action.
///
/// ```swift
/// let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text to the clipboard")
/// let document = try AppleDocument(components: [], tools: [], actions: [copy]) { event in
///     if case .custom("CopyToClipboard", let params) = event.request { print(params) }
/// }
/// document.push(#"root = Button("Copy", @CopyToClipboard("hello"))"#)
/// document.finish()
/// ```
public struct CustomAction: Sendable {
    let name: String
    let parameters: [String]
    let description: String

    /// Creates a registration. Every parameter is required. A button whose argument is null does nothing.
    ///
    /// - Parameters:
    ///   - name: An uppercase identifier that is not a built-in action or component.
    ///   - parameters: Ordered positional parameter names.
    ///   - description: Instructions for the model prompt.
    public init(_ name: String, parameters: [String], description: String) {
        self.name = name
        self.parameters = parameters
        self.description = description
    }
}

/// A registration that the document refused before evaluating any program.
public struct RegistrationError: Error, Equatable, CustomStringConvertible, LocalizedError {
    /// The rejected component, tool or action name.
    public let name: String
    /// Why the registration was refused.
    public let reason: String
    public var description: String { reason + ": " + name }
    public var errorDescription: String? { description }
}

/// A native view factory with ordered arguments and a typed, decodable payload.
///
/// ```swift
/// struct Score: Decodable { let points: Int }
/// let score = NativeComponent("Score", arguments: ["points"], description: "Score in points",
///     make: { NSTextField(labelWithString: "") },
///     update: { (field: NSTextField, value: Score) in field.stringValue = "\(value.points) pts" },
///     pdfText: { "\($0.points) points" })
/// let model = try AppleDocument(components: [score])
/// model.push("root = Score(42)")
/// model.finish()
/// ```
///
/// Side effects belong in user-initiated controls. Make the update closure idempotent,
/// because the same node may receive many updates during streaming.
@MainActor
public struct NativeComponent {
    let name: String
    let arguments: [String]
    let description: String
    let decode: (Data) throws -> ConfiguredView

    /// Creates a registration. Argument names must match the payload's coding keys.
    ///
    /// - Parameters:
    ///   - name: An uppercase component identifier unique within this document.
    ///   - arguments: Ordered positional argument names.
    ///   - description: Instructions for the model prompt.
    ///   - make: Creates an AppKit view for a new node.
    ///   - update: Applies a successfully decoded payload to the existing view.
    ///   - pdfText: Produces the text representation included in a PDF.
    public init<View: NSView, Value: Decodable>(_ name: String, arguments: [String], description: String,
        make: @escaping () -> View, update: @escaping (View, Value) -> Void,
        pdfText: @escaping (Value) -> String) {
        self.name = name
        self.arguments = arguments
        self.description = description
        decode = { data in
            let value = try JSONDecoder().decode(Value.self, from: data)
            return ConfiguredView(make: make, apply: { view in
                guard let view = view as? View else { preconditionFailure("Mismatched component view") }
                update(view, value)
            }, text: pdfText(value))
        }
    }
}

struct ConfiguredView {
    let make: @MainActor () -> NSView
    let apply: @MainActor (NSView) -> Void
    let text: String
}

import AppKit
import OpenUILang

/// An action request that the embedding app can review after a button press.
///
/// Attach a handler with ``AppleDocument/init(components:onAction:)``. The renderer
/// never opens a URL or sends a message. The host decides what is appropriate.
public enum HostAction: Equatable, Sendable {
    /// An HTTPS URL with a host. Check your domain allowlist before opening it.
    ///
    /// A booking button might propose an HTTPS reservation page. Inspect the exact host, path and parameters before presenting it. Decide whether the action needs confirmation.
    ///
    /// The document rejects insecure destinations and URLs containing credentials. A permitted scheme alone does not establish trust. Register the handler with ``AppleDocument/init(components:onAction:)``.
    case openURL(URL)
    /// A follow-up request with optional context serialized as JSON.
    ///
    /// Use the message as the proposed next turn. A travel planner could request nearby places once a person chooses a destination. Show the proposed message to the user when appropriate.
    ///
    /// Treat the context as untrusted input. Decode only the fields your server accepts and keep unrelated form data local. The host controls when to start the next stream.
    case continueConversation(message: String, contextJSON: String?)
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

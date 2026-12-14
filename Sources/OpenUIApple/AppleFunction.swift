import OpenUILang

/// A synchronous, side-effect-free calculation. Keep network or disk operations in AppleTool.
public struct AppleFunction: Sendable {
    public enum Kind: String, Sendable { case number, string, boolean, array, object, any }
    public struct Parameter: Sendable {
        let name: String
        let kind: Kind
        let optional: Bool
        public init(_ name: String, _ kind: Kind, optional: Bool = false) {
            self.name = name
            self.kind = kind
            self.optional = optional
        }
    }

    let name: String
    let parameters: [Parameter]
    let returns: Kind
    let description: String
    let call: LibraryFunction

    /// Declare parameters in OpenUI positional order. The handler receives validated arguments by name.
    public init(_ name: String, parameters: [Parameter], returns: Kind, description: String,
                call: @escaping @Sendable (PropObject) throws -> PropValue) {
        self.name = name
        self.parameters = parameters
        self.returns = returns
        self.description = description
        self.call = LibraryFunction(call)
    }

    var definition: PropValue {
        func type(_ kind: Kind) -> PropValue {
            kind == .any ? .record([]) : .record([("type", .string(kind.rawValue))])
        }
        return .record([
            ("description", .string(description)),
            ("params", .record([
                ("type", .string("object")),
                ("properties", .record(parameters.map { ($0.name, type($0.kind)) })),
                ("required", .list(parameters.filter { !$0.optional }.map { .string($0.name) }))
            ])),
            ("returns", type(returns))
        ])
    }

    var metadata: PropValue {
        let params = parameters.map { $0.name + ($0.optional ? "?" : "") + ": " + $0.kind.rawValue }
        let signature = "\(name)(\(params.joined(separator: ", "))) → \(returns.rawValue)"
        return .record([("signature", .string(signature)), ("description", .string(description))])
    }
}

struct FunctionRegistry {
    private static let base: PropObject = {
        do {
            let value = try PropValue(json: LangText(IntelligentFunctions.manifest))
            guard case .object(let data) = value.kind else { preconditionFailure("Invalid function manifest") }
            return data
        } catch { preconditionFailure("Invalid function manifest: \(error)") }
    }()

    let metadata: PropValue
    let definitions: PropValue
    let implementations: [String: LibraryFunction]

    init(_ extra: [AppleFunction], environment: FunctionEnvironment) {
        guard case .object(let meta)? = Self.base["functions"]?.kind,
              case .object(let schema)? = Self.base["schema"]?.kind else {
            preconditionFailure("Missing generated function schema")
        }
        metadata = .record(meta.entries + extra.map { ($0.name, $0.metadata) })
        definitions = .record(schema.entries + extra.map { ($0.name, $0.definition) })
        var calls = IntelligentFunctions.calls.mapValues { call in
            LibraryFunction { arguments in
                try FunctionContext.$current.withValue(environment) { try call(arguments) }
            }
        }
        for item in extra { calls[item.name] = item.call }
        implementations = calls
    }

    var prompt: String {
        guard case .object(let entries) = metadata.kind else { preconditionFailure("Missing function metadata") }
        return entries.entries.map { entry in
            guard case .object(let data) = entry.value.kind, let signature = data["signature"], let description = data["description"]
            else { preconditionFailure("Incomplete function: \(entry.key)") }
            return "@\(signature.text) — \(description.text)"
        }.joined(separator: "\n")
    }
}

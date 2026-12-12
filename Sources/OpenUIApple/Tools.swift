import Foundation
import OpenUILang

/// A host-provided operation with typed JSON input and output.
///
/// Register reads separately from writes. A query runs automatically after parsing.
/// A mutation needs a user pressing a button with `@Run`. Validate user permissions
/// inside the handler and ask for confirmation before any irreversible change.
///
/// ```swift
/// struct Request: Decodable { let quantity: Int }
/// let quote = AppleTool("quote", kind: .query, description: "Cost for {quantity}") {
///     (request: Request) in request.quantity * 12
/// }
/// let document = try AppleDocument(components: [], tools: [quote])
/// document.push("price = Query(\"quote\", {quantity: 4}, 0)\nroot = Metric(\"Cost\", price)")
/// document.finish()
/// ```
public struct AppleTool {
    /// Whether an operation may run automatically or needs an explicit action.
    ///
    /// Choose a query for repeatable reads such as estimating a print price.
    /// Choose a mutation when the operation changes stored data. The document
    /// rejects a program that tries to call a mutation as a query.
    public enum Kind: String {
        /// Reads data after the answer finishes or the query inputs change.
        ///
        /// Use a query for a read that is safe to repeat. The Print quote example
        /// recalculates the price when the quantity changes. An unrelated edit
        /// reuses the cached result.
        ///
        /// After a failure, offer a retry through ``AppleDocument/retryQueries()``.
        case query

        /// Changes data after an explicit action requests the operation.
        ///
        /// In Print quote, pressing Save quote runs a named mutation. A second
        /// press during the same operation cannot start a duplicate write.
        /// Later action steps run only if the operation succeeds.
        ///
        /// Authorize each write in the handler. Retrying queries leaves failed
        /// mutations untouched.
        case mutation

        /// Decodes a tool category from an exact configuration value.
        ///
        /// The accepted values are `query` and `mutation`. Reject unknown spellings
        /// when reading a configuration file. Do not give an unrecognized operation
        /// permission to run automatically.
        public init?(rawValue: String) {
            switch rawValue {
            case "query": self = .query
            case "mutation": self = .mutation
            default: return nil
            }
        }
    }
    let name: String
    let kind: Kind
    let description: String
    let invoke: @MainActor (PropValue) async throws -> PropValue

    /// Wraps an asynchronous host operation. The description should include its argument shape.
    public init<Input: Decodable, Output: Encodable>(_ name: String, kind: Kind, description: String,
        perform: @escaping @MainActor (Input) async throws -> Output) {
        self.name = name
        self.kind = kind
        self.description = description
        invoke = { args in
            let input = try JSONDecoder().decode(Input.self, from: Data(args.json().string.utf8))
            let output = try await perform(input)
            let data = try JSONEncoder().encode(output)
            return try PropValue(json: LangText(String(decoding: data, as: UTF8.self)))
        }
    }
}

@MainActor
final class ToolSession {
    let registry: [String: AppleTool]
    private var keys: [String: String] = [:]
    private var jobs: [String: Task<Void, Never>] = [:]
    private var timers: [String: Task<Void, Never>] = [:]
    private var results: [String: PropValue] = [:]
    private var mutations: [String: MutationResult] = [:]
    private(set) var failures: [String: String] = [:]
    var pending: Set<String> { Set(jobs.keys) }
    var changed: (() -> Void)?

    init(_ tools: [AppleTool]) throws {
        var index: [String: AppleTool] = [:]
        for tool in tools {
            guard !tool.name.isEmpty, index[tool.name] == nil else {
                throw OpenUIError(source: .parser, code: .parseFailed, message: "Empty or duplicate tool name: " + tool.name)
            }
            index[tool.name] = tool
        }
        registry = index
    }

    deinit {
        for job in jobs.values { job.cancel() }
        for timer in timers.values { timer.cancel() }
    }

    func reset() {
        for job in jobs.values { job.cancel() }
        for timer in timers.values { timer.cancel() }
        jobs.removeAll()
        timers.removeAll()
        keys.removeAll()
        results.removeAll()
        mutations.removeAll()
        failures.removeAll()
    }

    func context(_ state: PropObject, report: @escaping @Sendable (OpenUIError) -> Void) -> EvaluationContext {
        EvaluationContext(state: state, queryResults: results, mutationResults: mutations, reportError: report)
    }

    func invalidate(_ id: String) {
        jobs.removeValue(forKey: id)?.cancel()
        timers.removeValue(forKey: id)?.cancel()
        keys[id] = nil
        failures[id] = nil
        results[id] = nil
    }

    func sync(_ parsed: ParseResult, state: PropObject) -> [String] {
        var errors: [String] = []
        guard parsed.queryStatements.count + parsed.mutationStatements.count <= 32 else {
            return ["Limit of 32 tool statements exceeded."]
        }
        for query in parsed.queryStatements {
            let id = query.statementId
            if query.waitFor?.contains(where: { results[$0] == nil }) == true {
                invalidate(id)
                continue
            }
            let sink = Diagnostics()
            let node = parsed.toQueryNode(query, context(state, report: { sink.log($0) }))
            if !sink.errors.isEmpty {
                invalidate(id)
                errors += sink.errors
                continue
            }
            guard node.complete, let tool = registry[node.toolName], tool.kind == .query else {
                invalidate(id)
                errors.append("Unregistered or incomplete query: " + id)
                continue
            }
            guard keys[id] != node.cacheKey else { continue }
            invalidate(id)
            keys[id] = node.cacheKey
            jobs[id] = Task { [weak self] in
                do {
                    try Task.checkCancellation()
                    let output = try await tool.invoke(node.args)
                    guard !Task.isCancelled, let self else { return }
                    self.results[id] = output
                    if let seconds = node.refreshInterval, seconds.isFinite, seconds > 0 {
                        self.timers[id] = Task { [weak self] in
                            do { try await Task.sleep(for: .seconds(min(86400, max(1, seconds)))) }
                            catch { return }
                            guard !Task.isCancelled else { return }
                            self?.keys[id] = nil
                            self?.changed?()
                        }
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.failures[id] = error.localizedDescription
                }
                self?.jobs[id] = nil
                self?.changed?()
            }
        }
        for mutation in parsed.mutationStatements {
            let sink = Diagnostics()
            let node = parsed.toMutationNode(mutation, context(state, report: { sink.log($0) }))
            errors += sink.errors
            if registry[node.toolName]?.kind != .mutation {
                errors.append("Unregistered mutation: " + node.statementId)
            }
        }
        return errors
    }

    func run(_ node: MutationNode, then resume: @escaping () -> Void) {
        let id = node.statementId
        guard jobs[id] == nil, let tool = registry[node.toolName], tool.kind == .mutation else { return }
        failures[id] = nil
        mutations[id] = MutationResult(status: .loading)
        jobs[id] = Task { [weak self] in
            do {
                try Task.checkCancellation()
                let output = try await tool.invoke(node.args)
                guard !Task.isCancelled, let self else { return }
                self.jobs[id] = nil
                self.mutations[id] = MutationResult(status: .success, data: output)
                resume()
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.jobs[id] = nil
                self.failures[id] = error.localizedDescription
                self.mutations[id] = MutationResult(status: .error, error: .string(error.localizedDescription))
                self.changed?()
            }
        }
        changed?()
    }
}

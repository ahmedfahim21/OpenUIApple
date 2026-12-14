import Foundation
import OpenUILang

/// Streams a model's answer from an OpenAI-compatible Chat Completions endpoint, such as OpenUI Cloud.
///
/// The client sends one system prompt and one request, then yields the answer's text as it arrives. Pass the stream straight to ``AppleDocument/consume(_:)``:
///
/// ```swift
/// let model = ChatCompletions.openUICloud(apiKey: key)
/// try await document.consume(model.stream(system: document.cloudPrompt, user: "Split a 96 dollar dinner three ways"))
/// ```
///
/// Any endpoint that speaks the same protocol works, including OpenAI, OpenRouter, Groq and a local Ollama or LM Studio server. With those, send ``AppleDocument/prompt`` as the system prompt instead of ``AppleDocument/cloudPrompt``.
///
/// A shipped app should not contain a provider key. Point `baseURL` at your own backend, which adds the key and forwards the request, and leave `apiKey` empty. See <doc:GettingStarted#Stream-from-a-model>.
public struct ChatCompletions: Sendable {
    /// The API root that `chat/completions` is appended to, such as `https://api.thesys.dev/v1`.
    public var baseURL: URL
    /// The model name, such as `openai/gpt-5.5` on OpenUI Cloud.
    public var model: String
    /// Sent as a bearer token. Leave it empty for a local server or your own backend.
    public var apiKey: String?
    /// The session that sends requests.
    public var session: URLSession

    /// Creates a client for an OpenAI-compatible endpoint.
    public init(baseURL: URL, model: String, apiKey: String? = nil, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.session = session
    }

    /// The OpenUI Cloud API root.
    public static let openUICloudURL = URL(string: "https://api.thesys.dev/v1")!

    /// A client for OpenUI Cloud, which checks each answer against your library and corrects errors as it streams.
    ///
    /// Create a key in the [Thesys Console](https://console.thesys.dev/keys) and send ``AppleDocument/cloudPrompt`` as the system prompt.
    public static func openUICloud(apiKey: String, model: String = "openai/gpt-5.5", session: URLSession = .shared) -> ChatCompletions {
        ChatCompletions(baseURL: openUICloudURL, model: model, apiKey: apiKey, session: session)
    }

    /// Sends the prompt and request, and yields the answer's text as it arrives.
    ///
    /// The stream throws ``ModelError`` when the endpoint refuses the request, reports an error, stops at its output limit or closes before the answer is complete. Cancelling the consuming task cancels the request.
    public func stream(system: String, user: String) -> AsyncThrowingStream<String, Error> {
        let request: URLRequest
        do { request = try makeRequest(system: system, user: user) }
        catch { return AsyncThrowingStream { $0.finish(throwing: error) } }
        let session = session
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: request)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard (200..<300).contains(status) else {
                        var body = Data()
                        for try await byte in bytes {
                            body.append(byte)
                            if body.count >= 16_384 { break }
                        }
                        throw ModelError(status: status, message: Self.errorMessage(body, status: status))
                    }
                    var finished = false
                    for try await line in bytes.lines {
                        switch try Self.event(line) {
                        case .text(let text): continuation.yield(text)
                        case .finished: finished = true
                        case .done: finished = true
                        case .ignored: break
                        }
                    }
                    guard finished else { throw ModelError(status: nil, message: "The connection closed before the model finished.") }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func makeRequest(system: String, user: String) throws -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: "chat/completions"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if let apiKey, !apiKey.isEmpty { request.setValue("Bearer " + apiKey, forHTTPHeaderField: "Authorization") }
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "stream": true,
            "messages": [["role": "system", "content": system], ["role": "user", "content": user]]
        ] as [String: Any], options: [.sortedKeys])
        return request
    }

    enum Event: Equatable { case text(String), finished, done, ignored }

    /// Reads one server-sent event line of a Chat Completions stream.
    static func event(_ line: String) throws -> Event {
        guard line.hasPrefix("data:") else { return .ignored }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if payload == "[DONE]" { return .done }
        guard let object = try JSONSerialization.jsonObject(with: Data(payload.utf8)) as? [String: Any] else {
            throw ModelError(status: nil, message: "The endpoint sent an event that is not a JSON object.")
        }
        if let error = object["error"] {
            throw ModelError(status: nil, message: message(error) ?? "The endpoint reported an error.")
        }
        guard let choice = (object["choices"] as? [[String: Any]])?.first else { return .ignored }
        switch choice["finish_reason"] as? String {
        case "length": throw ModelError(status: nil, message: "The model stopped at its output limit, so the answer is incomplete.")
        case "content_filter": throw ModelError(status: nil, message: "The provider's content filter stopped the answer.")
        case .some: return .finished
        case .none: break
        }
        if let text = (choice["delta"] as? [String: Any])?["content"] as? String, !text.isEmpty { return .text(text) }
        return .ignored
    }

    static func errorMessage(_ body: Data, status: Int) -> String {
        if let object = try? JSONSerialization.jsonObject(with: body), let text = message(object) { return text }
        let text = String(decoding: body, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? HTTPURLResponse.localizedString(forStatusCode: status).capitalized : String(text.prefix(500))
    }

    private static func message(_ value: Any) -> String? {
        if let text = value as? String, !text.isEmpty { return text }
        guard let object = value as? [String: Any] else { return nil }
        if let text = object["message"] as? String, !text.isEmpty { return text }
        return object["error"].flatMap(message)
    }
}

/// A request a model endpoint refused or an answer it could not complete.
public struct ModelError: Error, Equatable, LocalizedError, CustomStringConvertible {
    /// The HTTP status, when the endpoint refused the request.
    public let status: Int?
    /// The endpoint's explanation, or what went wrong with the stream.
    public let message: String

    /// Creates an error.
    public init(status: Int?, message: String) {
        self.status = status
        self.message = message
    }

    public var description: String { status.map { "HTTP \($0): " + message } ?? message }
    public var errorDescription: String? { description }
}

extension AppleDocument {
    static let cloudMarker = "]]>openui:config\n"

    /// Builds OpenUI Cloud's configuration block: this library without its prose signatures, then ``prompt``.
    static func cloudPrompt(spec: String, prompt: String) throws -> String {
        guard case .object(let object) = try PropValue(json: LangText(spec)).kind else {
            throw ModelError(status: nil, message: "The library specification is not a JSON object.")
        }
        let library = PropValue.record(object.entries.filter { $0.key != "components" && $0.key != "functions" }.map { ($0.key, $0.value) })
        return cloudMarker + PropValue.record([("chatLibrary", library)]).json().string + "\n" + prompt
    }
}

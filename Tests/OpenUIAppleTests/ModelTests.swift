import Foundation
import Testing
@testable import OpenUIApple
import OpenUILang

/// Serves canned responses per host, and records the request each host received.
final class StubEndpoint: URLProtocol, @unchecked Sendable {
    struct Reply { let status: Int; let body: String }
    nonisolated(unsafe) private static var replies: [String: Reply] = [:]
    nonisolated(unsafe) private static var received: [String: (URLRequest, Data)] = [:]
    private static let lock = NSLock()

    static func session(host: String, status: Int = 200, body: String) -> URLSession {
        lock.withLock { replies[host] = Reply(status: status, body: body) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubEndpoint.self]
        return URLSession(configuration: configuration)
    }

    static func request(for host: String) -> (URLRequest, Data)? { lock.withLock { received[host] } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let host = request.url?.host() ?? ""
        var body = Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        let reply = Self.lock.withLock { () -> Reply? in
            Self.received[host] = (request, body)
            return Self.replies[host]
        }
        guard let reply, let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/event-stream"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
struct ModelTests {
    /// One server-sent event carrying a piece of the answer.
    func piece(_ text: String) -> String {
        let json = String(decoding: try! JSONSerialization.data(withJSONObject: ["choices": [["index": 0, "delta": ["content": text]]]]), as: UTF8.self)
        return "data: " + json + "\n\n"
    }
    let stop = #"data: {"choices":[{"index":0,"delta":{},"finish_reason":"stop"}]}"# + "\n\n"

    func collect(_ stream: AsyncThrowingStream<String, Error>) async throws -> String {
        var text = ""
        for try await chunk in stream { text += chunk }
        return text
    }

    @Test func streamsTheAnswerIntoADocumentAndSendsOneRequest() async throws {
        let body = ": keep-alive\n\n" + #"data: {"choices":[{"index":0,"delta":{"role":"assistant"}}]}"# + "\n\n"
            + piece("root = Card([title])\n") + piece("title = Heading(\"Dinner") + piece(" split\")") + stop + "data: [DONE]\n\n"
        let model = ChatCompletions(baseURL: URL(string: "https://stream.test/v1")!, model: "test-model", apiKey: "sk-test",
                                    session: StubEndpoint.session(host: "stream.test", body: body))
        let document = try AppleDocument()
        try await document.consume(model.stream(system: "System rules", user: "Split dinner"))

        #expect(document.errors.isEmpty)
        #expect(document.blocks.map(\.type) == ["Heading"])
        #expect(document.blocks.first?["text"].text == "Dinner split")

        let (request, sent) = try #require(StubEndpoint.request(for: "stream.test"))
        #expect(request.url?.absoluteString == "https://stream.test/v1/chat/completions")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.value(forHTTPHeaderField: "Accept") == "text/event-stream")
        let json = try #require(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        #expect(Set(json.keys) == ["model", "stream", "messages"])
        #expect(json["model"] as? String == "test-model")
        #expect(json["stream"] as? Bool == true)
        let messages = try #require(json["messages"] as? [[String: String]])
        #expect(messages == [["role": "system", "content": "System rules"], ["role": "user", "content": "Split dinner"]])
    }

    @Test func aRefusedRequestThrowsTheStatusAndTheProvidersMessage() async throws {
        let model = ChatCompletions(baseURL: URL(string: "http://refused.test/v1")!, model: "m",
                                    session: StubEndpoint.session(host: "refused.test", status: 401, body: #"{"error":{"message":"Invalid API key","type":"auth"}}"#))
        await #expect(throws: ModelError(status: 401, message: "Invalid API key")) {
            _ = try await collect(model.stream(system: "s", user: "u"))
        }
        let (request, _) = try #require(StubEndpoint.request(for: "refused.test"))
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)

        let plain = ChatCompletions(baseURL: URL(string: "http://plain.test/v1")!, model: "m",
                                    session: StubEndpoint.session(host: "plain.test", status: 503, body: "upstream busy"))
        await #expect(throws: ModelError(status: 503, message: "upstream busy")) {
            _ = try await collect(plain.stream(system: "s", user: "u"))
        }
    }

    @Test func anIncompleteAnswerThrowsAfterItsText() async throws {
        let cases: [(String, String, String)] = [
            ("cut.test", piece("root = ") + #"data: {"choices":[{"index":0,"delta":{},"finish_reason":"length"}]}"# + "\n\n",
             "The model stopped at its output limit, so the answer is incomplete."),
            ("closed.test", piece("root = "), "The connection closed before the model finished."),
            ("failed.test", piece("root = ") + #"data: {"error":{"message":"Provider overloaded"}}"# + "\n\n", "Provider overloaded"),
        ]
        for (host, body, message) in cases {
            let model = ChatCompletions(baseURL: URL(string: "https://\(host)/v1")!, model: "m", apiKey: "k",
                                        session: StubEndpoint.session(host: host, body: body))
            var text = ""
            await #expect(throws: ModelError(status: nil, message: message)) {
                for try await chunk in model.stream(system: "s", user: "u") { text += chunk }
            }
            #expect(text == "root = ", "\(host) yields the text that arrived before failing")
        }
    }

    @Test func cloudPromptCarriesTheLibraryAndThePrompt() throws {
        let copy = CustomAction("CopyToClipboard", parameters: ["text"], description: "Copies text to the clipboard")
        let document = try AppleDocument(components: [], tools: [], actions: [copy]) { _ in }
        let prompt = document.cloudPrompt
        #expect(prompt.hasPrefix("]]>openui:config\n"))
        let lines = prompt.dropFirst("]]>openui:config\n".count).split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        #expect(String(lines[1]) == document.prompt)

        let config = try #require(try JSONSerialization.jsonObject(with: Data(lines[0].utf8)) as? [String: Any])
        #expect(Set(config.keys) == ["chatLibrary"])
        let library = try #require(config["chatLibrary"] as? [String: Any])
        #expect(Set(library.keys) == ["root", "schema"], "Cloud rejects the prose component list")
        #expect(library["root"] as? String == "Card")
        let schema = try #require(library["schema"] as? [String: Any])
        let defs = try #require(schema["$defs"] as? [String: [String: Any]])
        let spec = try #require(try JSONSerialization.jsonObject(with: Data(document.specJSON.utf8)) as? [String: Any])
        let components = try #require(spec["components"] as? [String: [String: String]])
        #expect(Set(defs.keys) == Set(components.keys))
        for (name, def) in defs {
            #expect(def["description"] as? String == components[name]?["description"], "\(name) keeps its description")
            #expect(def["properties"] is [String: Any], "\(name) has properties")
        }
        let actions = try #require(schema["actions"] as? [String: [String: Any]])
        #expect(actions["CopyToClipboard"]?["description"] as? String == "Copies text to the clipboard")

        // Argument order is positional, so the block must keep the library's property order.
        #expect(lines[0].contains(#""Metric":{"properties":{"label":{"type":"string"},"value":{}}"#))
    }

    @Test func openUICloudPointsAtTheGateway() {
        let model = ChatCompletions.openUICloud(apiKey: "sk-th-test")
        #expect(model.baseURL.absoluteString == "https://api.thesys.dev/v1")
        #expect(model.model == "openai/gpt-5.5")
        #expect(model.apiKey == "sk-th-test")
    }
}

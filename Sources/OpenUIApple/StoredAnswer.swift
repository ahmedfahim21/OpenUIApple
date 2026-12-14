import Foundation
import OpenUILang

/// An OpenUI stored message. Keep its host context out of model prompts.
public struct StoredAnswer: Equatable, Sendable {
    /// A message could not preserve the selected program or state.
    public enum Failure: Error {
        /// The supplied sections change when serialized and parsed again.
        case embeddedMarker
        /// A requested binding was absent from the document snapshot.
        case missingField
        /// The formState key must hold a JSON object keyed by binding name.
        case invalidState
    }
    /// Original OpenUI Lang program, including any literals supplied by the model.
    public let content: String
    /// Optional catalog identifier. The host chooses the matching document configuration.
    public let library: String?
    /// Host metadata. Documents save approved edits in a JSON formState object.
    public let context: String?
    /// Whether the message ended and can resume query evaluation on restore.
    public let finished: Bool

    private static let prefix = "]]>openui:"
    private static let marker = #/^\]\]>openui:([a-z]+)(?:\?(.*))?$/#

    /// Create a message and check that its contents survive a wire format round trip.
    public init(content: String, library: String? = nil, context: String? = nil, finished: Bool) throws {
        self.content = content
        self.library = library
        self.context = context
        self.finished = finished
        guard StoredAnswer(reading: encoded) == self else { throw Failure.embeddedMarker }
    }

    /// Parse a complete message or a cumulative stream prefix. A retry replaces all old sections.
    public init(reading text: String, streaming: Bool = false) {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: #"(?m)(?<=.)(?=\]\]>openui:content(?:\?|$))"#,
                                  with: "\n", options: .regularExpression).components(separatedBy: "\n")
        if streaming, let tail = lines.last {
            if tail.hasPrefix(Self.prefix) || Self.prefix.hasPrefix(tail) {
                lines.removeLast()
            } else if let start = tail.lastIndex(of: "]"), start > tail.startIndex {
                let marker = Self.prefix + "content"
                for length in stride(from: min(tail.count, marker.count), through: 1, by: -1)
                where marker.hasPrefix(tail.suffix(length)) {
                    lines[lines.count - 1] = String(tail.dropLast(length))
                    break
                }
            }
        }
        var program = [String](), metadata = [String]()
        var section = "content", id: String?, ended = false, hasContext = false
        for line in lines {
            if let match = line.wholeMatch(of: Self.marker) {
                let kind = String(match.1)
                if kind == "end" { ended = true; continue }
                section = kind
                if kind == "content" {
                    program.removeAll()
                    metadata.removeAll()
                    ended = false
                    hasContext = false
                    id = nil
                    if let query = match.2 {
                        let encoded = query.replacingOccurrences(of: "+", with: " ")
                        for pair in encoded.split(separator: "&") {
                            let fields = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                            if fields.count == 2, fields[0].removingPercentEncoding == "library" {
                                id = fields[1].removingPercentEncoding
                                break
                            }
                        }
                    }
                } else if kind == "context" { hasContext = true }
            } else if section == "content" { program.append(line) }
            else if section == "context" { metadata.append(line) }
        }
        content = program.joined(separator: "\n")
        context = hasContext ? metadata.joined(separator: "\n") : nil
        library = id
        finished = ended
    }

    /// Encode library metadata as form URL data. Only completed messages get an end marker.
    public var encoded: String {
        let attribute = library.map { id in
            let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789*-._")
            let value = id.addingPercentEncoding(withAllowedCharacters: safe)!.replacingOccurrences(of: "%20", with: "+")
            return "?library=" + value
        } ?? ""
        var lines = [Self.prefix + "content" + attribute, content]
        if let context { lines += [Self.prefix + "context", context] }
        if finished { lines.append(Self.prefix + "end") }
        return lines.joined(separator: "\n")
    }

    func formState() throws -> PropObject {
        guard let context else { return .empty }
        let value = try PropValue(json: LangText(context))
        guard case .object(let data) = value.kind, let state = data["formState"] else { return .empty }
        guard case .object(let fields) = state.kind else { throw Failure.invalidState }
        return fields
    }
}

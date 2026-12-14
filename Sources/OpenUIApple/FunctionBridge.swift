import Foundation
import OpenUILang

/// Per-document sources for calendar calculations, previews and reproducible replays.
public struct FunctionEnvironment: Sendable {
    let clock: @Sendable () -> Date
    let timeZone: TimeZone
    let random: @Sendable () -> Double

    /// Random draws must be in 0..<1. Pass fixed closures to replay an answer deterministically.
    public init(clock: @escaping @Sendable () -> Date = { Date() }, timeZone: TimeZone = .autoupdatingCurrent,
                random: @escaping @Sendable () -> Double = { Double.random(in: 0..<1) }) {
        self.clock = clock
        self.timeZone = timeZone
        self.random = random
    }
}

enum FunctionContext {
    @TaskLocal static var current = FunctionEnvironment()
}

protocol FunctionResult { var functionValue: PropValue { get } }
protocol FunctionArgument { static func read(_ value: PropValue) throws -> Self }
protocol FunctionChoice: RawRepresentable, FunctionArgument where RawValue == String {}

private enum Invalid: Error { case argument }
extension PropObject {
    func argument<T: FunctionArgument>(_ key: String) throws -> T { try T.read(self[key] ?? .null) }
}
extension FunctionChoice {
    static func read(_ value: PropValue) throws -> Self {
        guard let choice = Self(rawValue: try String.read(value)) else { throw Invalid.argument }
        return choice
    }
}
extension PropValue: FunctionResult, FunctionArgument {
    var isNull: Bool { self == .null }
    var functionValue: PropValue { self }
    static func read(_ value: PropValue) -> Self { value }
}
extension Double: FunctionResult, FunctionArgument {
    var functionValue: PropValue { .number(self) }
    static func read(_ value: PropValue) throws -> Self {
        guard let n = value.number else { throw Invalid.argument }
        return n
    }
}
extension String: FunctionResult, FunctionArgument {
    var functionValue: PropValue { .string(self) }
    static func read(_ value: PropValue) throws -> Self {
        guard value.isString else { throw Invalid.argument }
        return value.text
    }
}
extension Bool: FunctionResult, FunctionArgument {
    var functionValue: PropValue { .bool(self) }
    static func read(_ value: PropValue) throws -> Self {
        guard case .bool(let b) = value.kind else { throw Invalid.argument }
        return b
    }
}
extension Array: FunctionResult where Element: FunctionResult {
    var functionValue: PropValue { .list(map(\.functionValue)) }
}
extension Array: FunctionArgument where Element: FunctionArgument {
    static func read(_ value: PropValue) throws -> Self {
        guard case .array(let a) = value.kind else { throw Invalid.argument }
        return try a.items.map(Element.read)
    }
}
extension Optional: FunctionArgument where Wrapped: FunctionArgument {
    static func read(_ value: PropValue) throws -> Self {
        value.isNull ? nil : try Wrapped.read(value)
    }
}
extension Optional: FunctionResult where Wrapped: FunctionResult {
    var functionValue: PropValue { self?.functionValue ?? .null }
}
extension OIUFnTextOrNumber: FunctionArgument, FunctionResult {
    static func read(_ value: PropValue) throws -> Self {
        value.isString ? .text(value.text) : .number(try Double.read(value))
    }
    var functionValue: PropValue {
        switch self { case .number(let n): .number(n); case .text(let t): .string(t) }
    }
}
extension OIUFnListOrText: FunctionArgument, FunctionResult {
    static func read(_ value: PropValue) throws -> Self {
        value.isString ? .text(value.text) : .list(try [PropValue].read(value))
    }
    var functionValue: PropValue {
        switch self { case .list(let a): .list(a); case .text(let t): .string(t) }
    }
}
extension OIUFnKeyValue: FunctionResult {
    var functionValue: PropValue { .record([("key", key.functionValue), ("value", .number(value))]) }
}
extension OIUFnBin: FunctionResult {
    var functionValue: PropValue { .record([("key", .string(key)), ("value", .number(value))]) }
}
extension OIUFnSummary: FunctionResult {
    var functionValue: PropValue {
        .record([("count", .number(count)), ("min", .number(min)), ("max", .number(max)),
                 ("mean", .number(mean)), ("median", .number(median)), ("stdev", .number(stdev))])
    }
}

import Foundation
import OpenUIApple

@MainActor
final class PrintQuotes {
    struct Request: Decodable {
        let copies: Int
        func price() throws -> String {
            guard (1...20).contains(copies) else { throw QuoteError.invalidQuantity }
            return (Double(copies) * 1.25).formatted(.currency(code: "USD"))
        }
    }

    enum QuoteError: LocalizedError {
        case invalidQuantity
        var errorDescription: String? { "Choose between 1 and 20 copies." }
    }

    private var saved: [Request] = []
    var tools: [AppleTool] {
        [
            AppleTool("price", kind: .query, description: "Price for {copies: integer}") { (request: Request) in
                try request.price()
            },
            AppleTool("saveQuote", kind: .mutation, description: "Save {copies: integer} in memory") { [self] (request: Request) in
                let price = try request.price()
                saved.append(request)
                return "Saved quote \(saved.count)   ·   \(request.copies) prints   ·   \(price)"
            }
        ]
    }
}

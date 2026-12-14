import Foundation
import OpenUILang

/// The selection is a stable key, even if the model changes the order of the rows.
/// Validate the complete payload before a view indexes a cell or constructs a tree.
struct AnswerPanel: Equatable {
    enum Kind: String {
        case symbol = "Symbol", flashcard = "Flashcard"
        case gallery = "ImageGallery", comparison = "Comparison", timeline = "Timeline"
        case accordion = "Accordion", tabs = "Tabs", citation = "Citation"
        case chips = "SuggestionChips", ranked = "RankedList", calendar = "Calendar", tree = "TreeView"
    }

    static let symbols = ["calendar": "calendar", "clock": "clock.fill", "delivery": "shippingbox.fill",
                          "check": "checkmark.circle.fill", "warning": "exclamationmark.triangle.fill",
                          "book": "book.fill", "location": "mappin.circle.fill", "chart": "chart.bar.fill",
                          "budget": "creditcard.fill", "ticket": "ticket.fill"]

    let kind: Kind
    let title: String
    let selection: String
    let options: [String]
    let rows: [[String]]
    let problem: String?

    init?(_ block: Block) {
        guard let kind = Kind(rawValue: block.type) else { return nil }
        self.kind = kind
        title = kind == .citation ? block["source"].text : block.label
        selection = block.value.text
        options = block.options

        if kind == .symbol {
            rows = [[block["name"].text]]
            problem = Self.symbols[block["name"].text] != nil && !title.isEmpty ? nil : "needs a supported name and a label."
            return
        }
        if kind == .flashcard {
            rows = [[block["front"].text, block["back"].text, block["hint"].text]]
            problem = ["front", "back"].allSatisfy { block[$0].isString && !block[$0].text.isEmpty }
                && [PropValue.bool(true), .bool(false), .null].contains(block.value)
                ? nil : "needs a question, an answer and an optional Boolean."
            return
        }
        let items = block[kind == .comparison ? "rows" : "items"]
        var cells = Array(items.array.prefix(64))
        if kind == .ranked {
            cells.sort { ($0.array.dropFirst().first?.number ?? 0) > ($1.array.dropFirst().first?.number ?? 0) }
        }
        rows = kind == .citation ? [[block["locator"].text, block["quote"].text]] : cells.map { $0.array.prefix(3).map(\.text) }
        problem = Self.validate(block, kind: kind, items: items)
    }

    private static func validate(_ block: Block, kind: Kind, items: PropValue) -> String? {
        func valid(_ value: PropValue) -> Bool {
            value.isString && !value.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if kind == .citation {
            guard ["source", "locator", "quote"].allSatisfy({ valid(block[$0]) }),
                  block.value == .bool(true) || block.value == .bool(false) else {
                return "needs a source, locator, quote and Boolean."
            }
            return nil
        }
        guard valid(block["label"]), block.value.isString else { return "needs a label and string selection." }
        let selected = block.value.text
        if kind == .comparison || kind == .chips {
            let count = kind == .comparison ? 2...2 : 1...12
            guard count.contains(block.options.count), block["options"].array.allSatisfy(valid),
                  Set(block.options).count == block.options.count, block.options.contains(selected)
            else { return "needs \(count) unique options and a matching selection." }
            if kind == .chips { return nil }
        }
        let limit = kind == .tabs ? 8 : (kind == .gallery ? 12 : 64)
        guard case .array = items.kind, items.array.count <= limit,
              !items.array.isEmpty || kind == .calendar else { return "needs a list of up to \(limit) rows." }
        let width = [.timeline, .comparison, .ranked].contains(kind) ? 3 : 2
        var keys = Set<String>()
        for row in items.array {
            let cells = row.array
            guard cells.count == width else { return "needs \(width) cells per row." }
            for (index, cell) in cells.enumerated() {
                if kind == .ranked && index == 1 {
                    guard cell.number != nil else { return "needs numeric scores." }
                } else if !valid(cell) { return "needs nonempty text cells." }
            }
            let key = cells[0].text
            if kind == .calendar {
                if CalendarDay.date(key) == nil { return "needs valid event dates." }
                continue
            }
            if !keys.insert(key).inserted { return "needs unique row keys." }
            if kind == .tree {
                let parts = key.components(separatedBy: "/")
                guard parts.count <= 8, !parts.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty })
                else { return "needs nonempty paths up to eight levels deep." }
            }
        }
        if kind == .tree && keys.contains(where: { key in keys.contains { $0.hasPrefix(key + "/") } }) {
            return "needs leaf paths only."
        }
        if kind == .calendar { return CalendarDay.date(selected) == nil ? "needs a YYYY-MM-DD selection." : nil }
        if kind == .comparison || (kind == .accordion && selected.isEmpty) { return nil }
        return keys.contains(selected) ? nil : "needs a selection matching the first cell of a row."
    }

    /// Preserve the evidence behind each choice when handing an answer to PDFKit.
    var lines: [String] {
        if let problem { return [kind.rawValue + " " + problem] }
        if kind == .symbol { return [title] }
        if kind == .flashcard { return [rows[0][0], rows[0][1]] }
        if kind == .citation { return [title + " · " + rows[0][0], rows[0][1]] }
        var result = [title + (selection.isEmpty ? "" : " · " + selection)]
        if !options.isEmpty { result.append(options.joined(separator: "   |   ")) }
        result += rows.map { $0.joined(separator: "   |   ") }
        return result
    }
}

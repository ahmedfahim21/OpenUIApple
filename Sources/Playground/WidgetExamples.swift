import OpenUIApple
import OpenUIAppleWidgets
import SwiftUI
import WidgetKit

/// Each saved answer has an explicit mapping. Never infer an export from arbitrary model text.
enum WidgetExample: String, CaseIterable {
    case podcast = "Studio metrics"
    case seats = "Venue capacity"
    case returns = "Bike return"
    case supplies = "Coffee stock"
    case festival = "Festival planner"

    case workshop = "Workshop plan"
    case market = "Market countdown"

    var layout: String {
        switch self {
        case .podcast: "Metrics"
        case .seats: "Comparison"
        case .returns, .workshop: "Progress"
        case .supplies: "List"
        case .festival, .market: "Countdown"
        }
    }

    var instruction: String {
        switch self {
        case .podcast: "Switch Week to Month to compare your audience across periods."
        case .seats: "Change walk-ins to compare each group’s share of occupied seats."
        case .returns: "Mark the helmet returned to complete all three checks."
        case .supplies: "Adjust daily demand to recalculate the weekend shopping list."
        case .market: "Choose the market day to move the countdown."
        case .workshop: "The ring shows how many of the 48 seats are booked."
        case .festival: "Select a festival date to move the countdown and its week strip."
        }
    }

    @MainActor func visual(from document: AppleDocument) throws -> AnswerVisual? {
        let visual: AnswerVisual
        switch self {
        case .podcast: return nil
        case .seats:
            let rows = try document.tableRows(at: 0)
            guard document.tableHeaders.first == ["Group", "Seats"] else { throw CocoaError(.fileReadCorruptFile) }
            let groups: [(String, Double)] = try rows.map { row in
                guard row.count == 2, let count = Double(row[1]), count.isFinite, count >= 0 else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return (row[0], count)
            }
            let total = groups.reduce(0) { $0 + $1.1 }
            guard total.isFinite, total > 0 else { throw CocoaError(.fileReadCorruptFile) }
            visual = .comparison(label: "Seats by group", bars: groups.map { name, count in
                .init(name: name, display: count.formatted(), fraction: count / total)
            })
        case .returns:
            let returned = try ["$lock", "$light", "$helmet"].map { key in
                guard let checked = try document.value(key, as: Bool.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return checked
            }
            visual = .progress(current: returned.filter { $0 }.count, total: returned.count)
        case .supplies:
            let rows = try document.tableRows(at: 0)
            guard document.tableHeaders.first == ["Supply", "Quantity", "Unit"] else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let names = try rows.prefix(AnswerVisual.limit).map { row in
                guard row.count == 3 else { throw CocoaError(.fileReadCorruptFile) }
                return "\(row[0]) · \(row[1]) \(row[2])"
            }
            visual = .list(names: names, total: rows.count)
        case .workshop:
            guard let guests = try document.value("$guests", as: Int.self) else { throw CocoaError(.fileReadCorruptFile) }
            visual = .progress(current: guests, total: 48)
        case .market, .festival:
            let format = DateFormatter()
            format.locale = Locale(identifier: "en_US_POSIX")
            format.calendar = Calendar(identifier: .gregorian)
            format.dateFormat = "yyyy-MM-dd"
            guard let raw = try document.value("$day", as: String.self), let day = format.date(from: raw),
                  format.string(from: day) == raw else { throw CocoaError(.fileReadCorruptFile) }
            visual = .countdown(day: day)
        }
        try visual.validate()
        return visual
    }
}

struct WidgetSizes: View {
    let entry: AnswerEntry
    @State private var size: Size

    private enum Size: String, CaseIterable {
        case compact = "Small + Medium"
        case large = "Large"
        case wide = "Extra large"
    }

    init(entry: AnswerEntry) {
        self.entry = entry
        if case .countdown = entry.visual { _size = State(initialValue: .large) }
        else { _size = State(initialValue: .compact) }
    }

    var body: some View {
        Picker("Widget size", selection: $size) {
            ForEach(Size.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented).labelsHidden()
        switch size {
        case .compact:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { compact }
                VStack(spacing: 18) { compact }
            }.frame(maxWidth: .infinity)
        case .large:
            card(.systemLarge, width: 332, height: 332)
                .frame(maxWidth: .infinity)
        case .wide:
            ScrollView(.horizontal) {
                card(.systemExtraLarge, width: 688, height: 332)
            }
        }
    }

    @ViewBuilder private var compact: some View {
        card(.systemSmall, width: 154, height: 154)
        card(.systemMedium, width: 332, height: 154)
    }

    func card(_ family: WidgetFamily, width: CGFloat, height: CGFloat) -> some View {
        AnswerWidgetView(entry, family: family)
            .padding(family == .systemSmall ? 15 : 20)
            .frame(width: width, height: height)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 24))
    }

    private var colors: [Color] {
        switch entry.visual {
        case .comparison: [Color(red: 0.08, green: 0.14, blue: 0.32), Color(red: 0.12, green: 0.31, blue: 0.58)]
        case .progress: [Color(red: 0.04, green: 0.15, blue: 0.19), Color(red: 0.07, green: 0.36, blue: 0.32)]
        case .list: [Color(red: 0.17, green: 0.09, blue: 0.33), Color(red: 0.38, green: 0.24, blue: 0.57)]
        case .countdown: [Color(red: 0.16, green: 0.08, blue: 0.18), Color(red: 0.52, green: 0.21, blue: 0.23)]
        case nil: [Color(red: 0.13, green: 0.09, blue: 0.36), .indigo]
        }
    }
}

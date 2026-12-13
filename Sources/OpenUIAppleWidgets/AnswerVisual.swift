import SwiftUI
import WidgetKit

/// Only approved display data crosses into WidgetKit. No document, URLs or bindings.
public enum AnswerVisual: Codable, Equatable, Sendable {
    public struct Bar: Codable, Equatable, Sendable {
        public let name: String
        public let display: String
        public let fraction: Double

        public init(name: String, display: String, fraction: Double) {
            self.name = name
            self.display = display
            self.fraction = fraction
        }
    }
    case comparison(label: String, bars: [Bar])
    case progress(current: Int, total: Int)
    case list(names: [String], total: Int)
    case countdown(day: Date)

    public enum ValidationError: Error, Equatable {
        case invalidComparison, invalidProgress, invalidList, invalidDate
    }

    public static let limit = 6

    /// Validate values received from storage before publishing the timeline.
    public func validate() throws {
        func valid(_ s: String, _ max: Int) -> Bool {
            !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && s.utf8.count <= max
                && s.rangeOfCharacter(from: .controlCharacters) == nil
        }
        switch self {
        case .comparison(let label, let bars):
            guard valid(label, 128), (2...Self.limit).contains(bars.count),
                bars.allSatisfy({
                    valid($0.name, 512) && valid($0.display, 128) && (0...1).contains($0.fraction)
                })
            else { throw ValidationError.invalidComparison }
        case .progress(let current, let total):
            guard total > 0, current >= 0, current <= total else { throw ValidationError.invalidProgress }
        case .list(let names, let total):
            guard total > 0, names.count == min(Self.limit, total), names.allSatisfy({ valid($0, 512) })
            else { throw ValidationError.invalidList }
        case .countdown(let day):
            guard day.timeIntervalSinceReferenceDate.isFinite else { throw ValidationError.invalidDate }
        }
    }

    /// Counts calendar days, including across daylight saving transitions.
    public static func dayDistance(_ day: Date, from date: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: day)
        ).day ?? 0
    }
}

/// The inner content of a system widget. Supply your own header, background and timeline.
/// A nil visual shows the entry’s metrics. Accessory families use the compact primary metric.
public struct AnswerVisualView: View {
    private let entry: AnswerEntry
    private let visual: AnswerVisual?
    private let family: WidgetFamily
    private let now: Date
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar

    public init(entry: AnswerEntry, visual: AnswerVisual?, family: WidgetFamily, now: Date) {
        self.entry = entry
        self.visual = visual
        self.family = family
        self.now = now
    }

    private var small: Bool {
        #if os(watchOS)
            true
        #else
            family == .systemSmall
        #endif
    }

    private var wide: Bool {
        #if os(watchOS)
            false
        #else
            family == .systemExtraLarge
        #endif
    }

    private var tall: Bool {
        #if os(watchOS)
            false
        #else
            wide || family == .systemLarge
        #endif
    }

    private var capacity: Int { tall ? AnswerVisual.limit : small ? 2 : 3 }
    private var accent: Color {
        if scheme == .light { return .accentColor }
        return switch visual {
        case .comparison: Color(red: 0.70, green: 0.81, blue: 1)
        case .progress: Color(red: 0.52, green: 0.94, blue: 0.78)
        case .countdown: Color(red: 1, green: 0.82, blue: 0.55)
        default: Color(red: 0.88, green: 0.80, blue: 1)
        }
    }

    public var body: some View {
        #if os(watchOS)
            AnswerMetrics(entry: entry, family: family)
        #else
            if small || family == .systemMedium || tall {
                VStack(alignment: .leading, spacing: tall ? 15 : 6) {
                    content
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                AnswerMetrics(entry: entry, family: family)
            }
        #endif
    }

    @ViewBuilder private var content: some View {
        switch visual {
        case .comparison(let label, let bars): comparison(label, bars)
        case .progress(let current, let total): progress(current, total)
        case .list(let names, let total): list(names, total)
        case .countdown(let day): countdown(day)
        case nil:
            if tall {
                Text(verbatim: entry.title).font(.system(size: wide ? 30 : 23)).lineLimit(2)
                Label {
                    Text(entry.date, format: .dateTime.month().day().hour().minute())
                } icon: {
                    Image(systemName: "clock")
                }.font(.callout).foregroundStyle(accent)
                Spacer(minLength: 0)
                Divider()
                HStack(alignment: .top, spacing: 16) {
                    metric(entry.primary)
                    if let other = entry.secondary { metric(other) }
                }
                Spacer(minLength: 0)
            } else {
                AnswerMetrics(entry: entry, family: family)
            }
        }
    }

    private func metric(_ value: AnswerEntry.Metric) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value.label).foregroundStyle(accent).font(.callout).lineLimit(2)
            Text(value.value).font(.system(size: wide ? 48 : 30, design: .rounded)).monospacedDigit()
                .lineLimit(2).minimumScaleFactor(0.55)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func comparison(_ label: String, _ bars: [AnswerVisual.Bar]) -> some View {
        VStack(alignment: .leading, spacing: tall ? 10 : 5) {
            HStack {
                Text(label).font(.system(size: tall ? 20 : 13)).lineLimit(1)
                Spacer(minLength: 1)
                if bars.count > capacity {
                    Text("+\(bars.count - capacity)").font(.caption)
                } else if wide {
                    Text(verbatim: entry.title).lineLimit(1).foregroundStyle(.secondary)
                }
            }
            ForEach(bars.prefix(capacity).indices, id: \.self) { index in
                let bar = bars[index]
                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        Text(bar.name).lineLimit(1)
                        Spacer(minLength: 0)
                        Text(bar.display).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .layoutPriority(1).foregroundStyle(accent)
                    }.font(.system(size: tall ? 14 : 12))
                    GeometryReader { proxy in
                        Capsule().fill(.primary.opacity(0.16)).overlay(alignment: .leading) {
                            Capsule().fill(accent).widgetAccentable().frame(
                                width: proxy.size.width
                                    * (bar.fraction.isFinite ? min(1, max(0, bar.fraction)) : 0)
                            )
                        }
                    }.frame(height: tall ? 7 : 4)
                }.accessibilityElement(children: .ignore).accessibilityLabel(
                    "\(bar.name), \(label), \(bar.display)")
            }
        }
    }

    private func progress(_ current: Int, _ total: Int) -> some View {
        let fraction = total > 0 ? min(1, max(0, Double(current) / Double(total))) : 0
        let diameter: CGFloat = small ? 62 : tall ? (wide ? 202 : 158) : 90
        let line: CGFloat = diameter * 0.09
        let stack =
            small || (tall && !wide)
            ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 20))
        return stack {
            ZStack {
                Circle().stroke(.primary.opacity(0.18), lineWidth: line)
                Circle().trim(from: 0, to: fraction).stroke(
                    accent, style: StrokeStyle(lineWidth: line, lineCap: .round)
                ).rotationEffect(.degrees(-90)).widgetAccentable()
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: diameter * 0.23, design: .rounded)).monospacedDigit()
            }.padding(line / 2).frame(width: diameter, height: diameter)
            VStack(alignment: small || (tall && !wide) ? .center : .leading, spacing: 2) {
                Text(verbatim: entry.title).lineLimit(tall ? 2 : 1).font(.system(size: tall ? 21 : 13))
                Text("\(current) of \(total) complete").font(.system(size: tall ? 16 : 11)).foregroundStyle(
                    accent
                )
                .lineLimit(1).minimumScaleFactor(0.8)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func list(_ names: [String], _ total: Int) -> some View {
        VStack(alignment: .leading, spacing: tall ? 11 : 6) {
            HStack {
                Text(verbatim: entry.title).font(.system(size: tall ? 21 : 14)).lineLimit(1)
                Spacer(minLength: 2)
                if total > min(names.count, capacity) {
                    Text("+\(total - min(names.count, capacity))").font(.caption).foregroundStyle(accent)
                }
            }
            ForEach(names.prefix(capacity).indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text((index + 1).formatted()).monospacedDigit().foregroundStyle(accent)
                    Text(names[index]).lineLimit(small || wide ? 2 : 1)
                }.font(.system(size: tall ? 15 : 12))
            }
        }
    }

    private func countdown(_ day: Date) -> some View {
        let distance = AnswerVisual.dayDistance(day, from: now, calendar: calendar)
        let stack =
            small
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 18))
        return VStack(alignment: .leading, spacing: 8) {
            if tall {
                Label {
                    Text(verbatim: entry.title).lineLimit(2)
                } icon: {
                    Image(systemName: "calendar").foregroundStyle(accent).widgetAccentable()
                }.font(.title2)
            }
            Spacer(minLength: 0)
            stack {
                Text(distance == 0 ? "Today" : "\(distance.magnitude)")
                    .font(.system(size: tall ? 66 : 35, design: .rounded)).monospacedDigit()
                    .minimumScaleFactor(0.55).lineLimit(1).foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 3) {
                    if distance != 0 {
                        Text(
                            distance > 0
                                ? (distance == 1 ? "day left" : "days left")
                                : (distance == -1 ? "day ago" : "days ago")
                        )
                        .font(.caption).foregroundStyle(accent)
                    }
                    if !tall { Text(verbatim: entry.title).lineLimit(1).font(.system(size: 14)) }
                    Text(day, format: .dateTime.day().month().year()).font(tall ? .title3 : .caption)
                }
            }
            Spacer(minLength: 0)
            if tall {
                HStack {
                    ForEach(-3...3, id: \.self) { offset in
                        if let date = calendar.date(byAdding: .day, value: offset, to: day) {
                            VStack(spacing: 5) {
                                Text(date, format: .dateTime.weekday(.narrow)).font(.caption)
                                Text(date, format: .dateTime.day()).monospacedDigit()
                            }.padding(.vertical, 9).frame(maxWidth: .infinity)
                                .foregroundStyle(offset == 0 ? (scheme == .dark ? Color.black : .white) : .primary)
                                .background(
                                    offset == 0 ? accent : .primary.opacity(0.10),
                                    in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
        }
    }
}

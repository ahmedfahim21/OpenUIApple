import OpenUIAppleWidgets
import SwiftUI
import Testing
import WidgetKit

struct AnswerVisualTests {
    private let now = Date(timeIntervalSinceReferenceDate: 86400)
    private var examples: [AnswerVisual] {
        [
            .progress(current: 2, total: 4),
            .comparison(
                label: "Parcels",
                bars: [
                    .init(name: "Market", display: "2", fraction: 0.5),
                    .init(name: "Library", display: "4", fraction: 1),
                ]),
            .list(names: ["Market", "Library", "Station", "Hall", "Office", "School"], total: 8),
            .countdown(day: now),
        ]
    }

    @Test func roundTripsAllCases() throws {
        for value in examples {
            try value.validate()
            let bytes = try JSONEncoder().encode(value)
            #expect(try JSONDecoder().decode(AnswerVisual.self, from: bytes) == value)
        }
        let previous = Data(
            #"{"comparison":{"label":"Parcels","bars":[{"name":"Market","display":"2","fraction":0.5},{"name":"Library","display":"4","fraction":1}]}}"#
                .utf8)
        #expect(try JSONDecoder().decode(AnswerVisual.self, from: previous) == examples[1])
    }

    @Test func rejectsMalformedSnapshots() {
        let bad: [(AnswerVisual, AnswerVisual.ValidationError)] = [
            (.progress(current: 0, total: 0), .invalidProgress),
            (.progress(current: 4, total: 3), .invalidProgress),
            (.list(names: ["One"], total: 2), .invalidList),
            (.list(names: ["A\nB"], total: 1), .invalidList),
            (
                .comparison(
                    label: "A",
                    bars: Array(repeating: .init(name: "B", display: "0", fraction: .nan), count: 2)),
                .invalidComparison
            ),
            (
                .comparison(
                    label: "A", bars: Array(repeating: .init(name: "B", display: "0", fraction: 0), count: 7)),
                .invalidComparison
            ),
            (.countdown(day: Date(timeIntervalSinceReferenceDate: .infinity)), .invalidDate),
        ]
        for (value, error) in bad {
            #expect(throws: error) { try value.validate() }
        }
    }

    @Test func calendarDaysAcrossSpringForward() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let start = try #require(calendar.date(from: .init(year: 2026, month: 3, day: 8, hour: 1)))
        let next = try #require(calendar.date(byAdding: .day, value: 1, to: start))
        #expect(next.timeIntervalSince(start) == 23 * 3600)
        #expect(AnswerVisual.dayDistance(next, from: start, calendar: calendar) == 1)
        #expect(AnswerVisual.dayDistance(start, from: next, calendar: calendar) == -1)
        #expect(
            AnswerVisual.dayDistance(start, from: start.addingTimeInterval(3600), calendar: calendar) == 0
        )
    }

    @Test func metricSnapshotCompatibility() throws {
        let old = Data(#"{"title":"Stops","date":86400,"primary":{"label":"Done","value":"2"}}"#.utf8)
        let decoder = JSONDecoder()
        let entry = try decoder.decode(AnswerEntry.self, from: old)
        #expect(entry == AnswerEntry(date: now, title: "Stops", primary: .init(label: "Done", value: "2")))
        #expect(!String(decoding: try JSONEncoder().encode(entry), as: UTF8.self).contains("visual"))
        for visual in examples {
            let snapshot = AnswerEntry(date: now, title: entry.title, primary: entry.primary, visual: visual)
            #expect(try decoder.decode(AnswerEntry.self, from: JSONEncoder().encode(snapshot)) == snapshot)
        }
        let invalid = AnswerEntry(date: now, title: entry.title, primary: entry.primary,
                                  visual: .progress(current: 4, total: 3))
        let data = try JSONEncoder().encode(invalid)
        #expect(throws: AnswerVisual.ValidationError.invalidProgress) {
            try decoder.decode(AnswerEntry.self, from: data)
        }
    }

    @MainActor @Test func rendersAllSystemSizes() throws {
        let entry = AnswerEntry(
            date: now, title: "Delivery run", primary: .init(label: "Stops", value: "4"),
            secondary: .init(label: "Parcels", value: "12"))
        let sizes: [(WidgetFamily, Int, Int)] = [
            (.systemSmall, 130, 104), (.systemMedium, 310, 104),
            (.systemLarge, 310, 270), (.systemExtraLarge, 660, 270),
        ]
        for (family, width, height) in sizes {
            var rendered = Set<Data>()
            for visual in examples.map(Optional.some) + [nil] {
                let view = AnswerVisualView(entry: entry, visual: visual, family: family, now: now)
                    .frame(width: CGFloat(width), height: CGFloat(height)).background(.black)
                    .environment(\.colorScheme, .dark)
                let image = try #require(ImageRenderer(content: view).cgImage)
                #expect(image.width == width && image.height == height)
                rendered.insert(try #require(image.dataProvider?.data) as Data)
            }
            #expect(rendered.count == 5)
        }
    }
}

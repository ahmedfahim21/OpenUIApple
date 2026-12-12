import AppKit
import OpenUIApple
import OpenUIAppleWidgets
import Testing

@MainActor
struct WidgetTests {
    @Test func publishesOnlyApprovedMetrics() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        doc.push(#"root = Column([Metric("Hours", 6), Metric("Private", "secret"), Metric("Count", 4)])"#)
        let now = Date(timeIntervalSince1970: 42)
        #expect(throws: AppleDocument.ExportError.unsettled) {
            try doc.widgetEntry(title: "Week", primary: "Count")
        }
        doc.finish()
        #expect(doc.widgetMetricLabels == ["Hours", "Private", "Count"])
        let entry = try doc.widgetEntry(title: "Week", primary: "Count", secondary: "Hours", date: now)
        let expected = AnswerEntry(date: now, title: "Week", primary: .init(label: "Count", value: "4"),
                                   secondary: .init(label: "Hours", value: "6"))
        #expect(entry == expected)
        let data = try JSONEncoder().encode(entry)
        #expect(!String(decoding: data, as: UTF8.self).contains("secret"))
        #expect(try JSONDecoder().decode(AnswerEntry.self, from: data) == entry)
        doc.applyPatch(#"root = Metric("Count", 7)"#)
        #expect(try doc.widgetEntry(title: "Week", primary: "Count", date: now) ==
            AnswerEntry(date: now, title: "Week", primary: .init(label: "Count", value: "7")))
        #expect(entry == expected)
        #expect(throws: AppleDocument.ExportError.missingMetric("Hours")) {
            try doc.widgetEntry(title: "Week", primary: "Count", secondary: "Hours")
        }
        doc.applyPatch(#"root = Column([Metric("A", 1), Metric("A", 2)])"#)
        #expect(doc.widgetMetricLabels.isEmpty)
        #expect(throws: AppleDocument.ExportError.ambiguousMetric("A")) {
            try doc.widgetEntry(title: "Week", primary: "A")
        }
    }
}

extension WidgetTests {
    @Test func optionalActivityProgress() throws {
        let old = Data(#"{"value":"Bookshop Mitte","detail":"1/4"}"#.utf8)
        let decoded = try JSONDecoder().decode(AnswerActivityState.self, from: old)
        #expect(decoded == AnswerActivityState(value: "Bookshop Mitte", detail: "1/4"))
        #expect(decoded.progress == nil)
        let invalidProgress = Data(#"{"value":"Bookshop Mitte","detail":"1/4","progress":4}"#.utf8)
        #expect(try JSONDecoder().decode(AnswerActivityState.self, from: invalidProgress) == decoded)
        for progress in [0.0, 0.25, 1.0] {
            let state = AnswerActivityState(value: decoded.value, detail: decoded.detail, progress: progress)
            #expect(state.progress == progress)
            let bytes = try JSONEncoder().encode(state)
            #expect(try JSONDecoder().decode(AnswerActivityState.self, from: bytes) == state)
        }
        for invalid in [-1.0, 1.01, .infinity, .nan] {
            #expect(AnswerActivityState(value: decoded.value, detail: decoded.detail, progress: invalid) == decoded)
        }
    }
}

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

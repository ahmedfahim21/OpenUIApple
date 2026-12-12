import AppKit
import EventKit
import MapKit
import OpenUIApple
import Testing

@MainActor
struct HandoffTests {
    @Test func exportSettledValuesWithoutPerformingActions() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        doc.push(#"""
        $hour = 15
        root = Column([Stepper("Hour", 0, 23, $hour), Route([["Depot", 52.5, 13.4], ["Café", 52.51, 13.42]]), Table(["Trip", "Cost"], [["Train, return", -9], [" =1+2", 3]])])
        """#)
        #expect(throws: AppleDocument.ExportError.unsettled) { try doc.mapItems() }
        doc.finish()
        let items = try doc.mapItems()
        #expect(items.map(\.name) == ["Depot", "Café"])
        #expect(items.map { $0.placemark.coordinate.latitude } == [52.5, 52.51])
        #expect(items.map { $0.placemark.coordinate.longitude } == [13.4, 13.42])
        #expect(doc.tableHeaders == [["Trip", "Cost"]])
        let csv = try doc.tableCSV(at: 0)
        #expect(String(decoding: csv, as: UTF8.self) == "\"Trip\",\"Cost\"\r\n\"Train, return\",\"-9\"\r\n\"' =1+2\",\"3\"\r\n")
        #expect(throws: AppleDocument.ExportError.missingTable) { try doc.tableCSV(at: -1) }
        let store = EKEventStore()
        let zone = try #require(TimeZone(identifier: "Europe/London"))
        let day = try Date("2026-07-12T00:00:00Z", strategy: .iso8601)
        let event = try doc.meetingDraft(in: store, title: "Review", day: day, timeZone: zone,
                                         hourBinding: "$hour", minutes: 60)
        #expect(event.startDate == day.addingTimeInterval(14 * 3600))
        #expect(event.endDate == day.addingTimeInterval(15 * 3600))
        #expect(event.title == "Review")
        #expect(event.timeZone == zone)
        #expect(event.isNew)
        let gap = try Date("2026-03-29T12:00:00Z", strategy: .iso8601)
        doc.reset()
        doc.push("$hour = 1\nroot = Stepper(\"Hour\", 0, 23, $hour)")
        doc.finish()
        #expect(throws: AppleDocument.ExportError.invalidMeeting) {
            try doc.meetingDraft(in: store, title: "Review", day: gap, timeZone: zone,
                                 hourBinding: "$hour", minutes: 60)
        }
    }
}

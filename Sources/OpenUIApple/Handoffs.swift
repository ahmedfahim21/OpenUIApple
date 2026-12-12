import EventKit
import Foundation
import MapKit

extension AppleDocument {
    /// Make an unsaved event from an integer hour binding and a host-selected day and time zone.
    /// Missing hours during a daylight saving transition fail. Repeated hours use the first occurrence.
    public func meetingDraft(in store: EKEventStore, title: String, day: Date, timeZone: TimeZone,
                             hourBinding: String, minutes: Int) throws -> EKEvent {
        try requireSettled()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let hour = try value(hourBinding, as: Int.self), (0...23).contains(hour),
              (1...1440).contains(minutes), !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day,
                                        matchingPolicy: .strict, repeatedTimePolicy: .first),
              calendar.isDate(start, inSameDayAs: day) else { throw ExportError.invalidMeeting }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.timeZone = timeZone
        event.startDate = start
        event.endDate = start.addingTimeInterval(TimeInterval(minutes * 60))
        return event
    }

    /// Named pins in document order. Offer a choice before opening a destination in Maps.
    /// A route contributes its stops, never the intermediate points along the road.
    public func mapItems() throws -> [MKMapItem] {
        try requireSettled()
        return blocks.flatMap(\.pins).map { pin in
            let coordinate = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)
            let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
            item.name = pin.name
            return item
        }
    }

    /// Export the selected table as UTF-8 CSV for Numbers. The zero-based index follows document order.
    /// Quote every field and prefix formula-like strings to keep generated text inert on import.
    public func tableCSV(at index: Int) throws -> Data {
        try requireSettled()
        let tables = blocks.filter { $0.type == "Table" }
        guard tables.indices.contains(index) else { throw ExportError.missingTable }
        let table = tables[index]
        let rows = [table["headers"].array] + table["rows"].array.map(\.array)
        func quote(_ text: String) -> String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
            let dangerous = trimmed.first.map { "=+-@".contains($0) } == true
            let numeric = Double(trimmed)?.isFinite == true
            let prefix = dangerous && !numeric ? "'" : ""
            return "\"" + prefix + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let lines = rows.map { row in row.map { quote($0.text) }.joined(separator: ",") }
        return Data((lines.joined(separator: "\r\n") + "\r\n").utf8)
    }
}

extension AppleDocument {
    /// Unique metric labels in display order. Ambiguous labels cannot identify an export.
    public var widgetMetricLabels: [String] {
        let labels = blocks.filter { $0.type == "Metric" && !$0.partial }.map(\.label)
        let counts = Dictionary(grouping: labels, by: { $0 }).mapValues(\.count)
        return labels.filter { !$0.isEmpty && counts[$0] == 1 }
    }

    /// Table headers in the same order as the indices passed to `tableCSV(at:)`.
    public var tableHeaders: [[String]] {
        blocks.filter { $0.type == "Table" }.map { $0["headers"].array.map(\.text) }
    }
}

extension AppleDocument {
    /// Text of each cell in display order, without CSV quoting or formula escaping.
    public func tableRows(at index: Int) throws -> [[String]] {
        try requireSettled()
        let tables = blocks.filter { $0.type == "Table" }
        guard tables.indices.contains(index) else { throw ExportError.missingTable }
        return tables[index]["rows"].array.map { $0.array.map(\.text) }
    }
}

/// Create an importable, single timed event without writing to Calendar.
public enum CalendarExport {
    /// Encode the title and absolute start and end times. Excludes attendees, alarms and private notes.
    @MainActor
    public static func data(for event: EKEvent, id: UUID = UUID(), created: Date = Date()) throws -> Data {
        guard let start = event.startDate, let end = event.endDate, end > start, !event.isAllDay,
              let title = event.title, !title.isEmpty else { throw AppleDocument.ExportError.invalidMeeting }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(secondsFromGMT: 0)
        format.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let escaped = title.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n", with: "\\n")
        let lines = [
            "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//OpenUIApple//Meeting//EN", "BEGIN:VEVENT",
            "UID:" + id.uuidString, "DTSTAMP:" + format.string(from: created),
            "DTSTART:" + format.string(from: start), "DTEND:" + format.string(from: end),
            "SUMMARY:" + escaped, "END:VEVENT", "END:VCALENDAR"
        ]
        var output = Data()
        for line in lines {
            var width = 0
            for scalar in line.unicodeScalars {
                let bytes = String(scalar).utf8
                if width + bytes.count > 75 {
                    output.append(contentsOf: "\r\n ".utf8)
                    width = 1
                }
                output.append(contentsOf: bytes)
                width += bytes.count
            }
            output.append(contentsOf: "\r\n".utf8)
        }
        return output
    }
}

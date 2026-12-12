import SwiftUI
import WidgetKit

/// A value-only timeline entry. The host chooses which metrics leave its document.
public struct AnswerEntry: TimelineEntry, Codable, Equatable, Sendable {
    public struct Metric: Codable, Equatable, Sendable {
        public let label: String
        public let value: String

        public init(label: String, value: String) {
            self.label = label
            self.value = value
        }
    }

    public let date: Date
    public let title: String
    public let primary: Metric
    public let secondary: Metric?

    public init(date: Date, title: String, primary: Metric, secondary: Metric? = nil) {
        self.date = date
        self.title = title
        self.primary = primary
        self.secondary = secondary
    }
}

/// Read-only content for a small or medium WidgetKit configuration.
/// The host supplies the container background and timeline refresh policy.
public struct AnswerWidgetView: View {
    private let family: WidgetFamily
    private let entry: AnswerEntry

    public init(_ entry: AnswerEntry, family: WidgetFamily) {
        self.entry = entry
        self.family = family
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: entry.title)
                .font(.subheadline)
                .foregroundStyle(.tint)
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                metric(entry.primary)
                if family == .systemMedium, let secondary = entry.secondary {
                    Divider().frame(height: 46)
                    metric(secondary)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .privacySensitive()
    }

    private func metric(_ item: AnswerEntry.Metric) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: item.value).font(.title.monospacedDigit())
            Text(verbatim: item.label).font(.caption).opacity(0.86)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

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
    @Environment(\.widgetFamily) private var environmentFamily
    private let family: WidgetFamily?
    private let entry: AnswerEntry

    public init(_ entry: AnswerEntry, family: WidgetFamily? = nil) {
        self.entry = entry
        self.family = family
    }

    public var body: some View {
        #if os(watchOS)
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: entry.title).font(.caption2)
            Text(verbatim: entry.primary.value + " " + entry.primary.label).font(.headline)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .privacySensitive()
        #else
        let size = family ?? environmentFamily
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: entry.title)
                .font(.subheadline)
                .widgetAccentable()
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                metric(entry.primary)
                if size == .systemMedium, let secondary = entry.secondary {
                    Divider().frame(height: 46)
                    metric(secondary)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .privacySensitive()
        #endif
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

/// The host owns timeline storage and refresh policy. Use a unique, stable widget kind.
public protocol AnswerTimelineProvider: TimelineProvider where Entry == AnswerEntry {
    static var kind: String { get }
    init()
}

/// Register in a host widget bundle with a timeline provider that reads approved snapshots.
public struct AnswerWidget<Provider: AnswerTimelineProvider>: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: Provider.kind, provider: Provider()) { entry in
            AnswerWidgetView(entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Saved answer")
        .description("See the latest values from an answer you chose.")
        #if os(watchOS)
        .supportedFamilies([.accessoryRectangular])
        #else
        .supportedFamilies([.systemSmall, .systemMedium])
        #endif
    }
}

/// The changing fields of a Live Activity, suitable for encoding on a Mac.
public struct AnswerActivityState: Codable, Hashable {
    public let value: String
    public let detail: String

    public init(value: String, detail: String) {
        self.value = value
        self.detail = detail
    }
}

/// Shared layout for a Lock Screen activity and the macOS content preview.
public struct AnswerActivityView: View {
    let title: String
    let state: AnswerActivityState
    public init(title: String, state: AnswerActivityState) {
        self.title = title
        self.state = state
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: title).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: state.value).font(.title2)
            Text(verbatim: state.detail).font(.subheadline)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .privacySensitive()
    }
}

#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit

/// A finite task with stable identity and two changing display values.
public struct AnswerActivity: ActivityAttributes {
    public typealias ContentState = AnswerActivityState

    public let title: String
    public init(title: String) { self.title = title }
}

/// Register this widget in the iOS host extension. The host starts, updates and ends the activity.
public struct AnswerLiveActivity: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: AnswerActivity.self) { context in
            AnswerActivityView(title: context.attributes.title, state: context.state)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(verbatim: context.attributes.title).font(.caption)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack {
                        Text(verbatim: context.state.value).font(.headline)
                        Text(verbatim: context.state.detail).font(.caption)
                    }.lineLimit(1).privacySensitive()
                }
            } compactLeading: {
                Image(systemName: "checklist")
            } compactTrailing: {
                Text(verbatim: context.state.detail).lineLimit(1).minimumScaleFactor(0.7).privacySensitive()
            } minimal: {
                Image(systemName: "checklist")
            }
        }
    }
}
#endif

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

    /// An optional presentation of additional values approved for this snapshot.
    public let visual: AnswerVisual?

    public init(date: Date, title: String, primary: Metric, secondary: Metric? = nil, visual: AnswerVisual? = nil) {
        self.date = date
        self.title = title
        self.primary = primary
        self.secondary = secondary
        self.visual = visual
    }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        let visual = try fields.decodeIfPresent(AnswerVisual.self, forKey: .visual)
        try visual?.validate()
        try self.init(date: fields.decode(Date.self, forKey: .date),
                      title: fields.decode(String.self, forKey: .title),
                      primary: fields.decode(Metric.self, forKey: .primary),
                      secondary: fields.decodeIfPresent(Metric.self, forKey: .secondary),
                      visual: visual)
    }
}

/// Adaptive content for a WidgetKit configuration.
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
        AnswerVisualView(entry: entry, visual: entry.visual, family: family ?? environmentFamily, now: .now)
            .privacySensitive()
    }
}

struct AnswerMetrics: View {
    let entry: AnswerEntry
    let family: WidgetFamily

    var body: some View {
        #if os(watchOS)
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: entry.title).font(.caption2).widgetAccentable()
            Text(verbatim: entry.primary.value + " " + entry.primary.label).font(.headline)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        #else
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: entry.title)
                .font(.subheadline)
                .widgetAccentable()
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
        #endif
    }

    private func metric(_ item: AnswerEntry.Metric) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: item.value).font(.title.monospacedDigit()).lineLimit(2)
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
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        #endif
    }
}

/// The changing fields of a Live Activity, suitable for encoding on a Mac.
public struct AnswerActivityState: Codable, Hashable {
    public let value: String
    public let detail: String

    /// Hosts can report finite task progress independently of the compact label.
    /// Omit it for open-ended activities or when the total isn't available yet.
    public let progress: Double?

    public init(value: String, detail: String, progress: Double? = nil) {
        self.value = value
        self.detail = detail
        self.progress = progress.flatMap { (0...1).contains($0) ? $0 : nil }
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(value: values.decode(String.self, forKey: .value),
                      detail: values.decode(String.self, forKey: .detail),
                      progress: values.decodeIfPresent(Double.self, forKey: .progress))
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
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Label {
                    Text(verbatim: title)
                } icon: {
                    Image(systemName: "checklist")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                Text(verbatim: state.value).font(.title2).lineLimit(2)
                if state.progress == nil && !state.detail.isEmpty {
                    Text(verbatim: state.detail).font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let progress = state.progress {
                ZStack {
                    Circle().stroke(.primary.opacity(0.16), lineWidth: 5)
                    Circle().trim(from: 0, to: progress)
                        .stroke(.mint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(verbatim: state.detail.isEmpty ? progress.formatted(.percent) : state.detail)
                        .font(.callout.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                        .padding(5)
                }
                .frame(width: 57, height: 57)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Progress")
                .accessibilityValue(Text(progress.formatted(.percent)))
            }
        }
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
                .foregroundStyle(.white)
                .activityBackgroundTint(Color(red: 0.15, green: 0.11, blue: 0.43))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    AnswerActivityView(title: context.attributes.title, state: context.state)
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

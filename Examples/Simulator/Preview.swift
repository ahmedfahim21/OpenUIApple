import ActivityKit
import AppIntents
import OpenUIAppleWidgets
import SwiftUI
import WidgetKit

// These are local resources installed with the simulator build. No model or server is involved.
private func read<T: Decodable>(_ name: String) throws -> T {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
        throw CocoaError(.fileNoSuchFile)
    }
    return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
}

#if WIDGET_EXTENSION
private struct SnapshotProvider: AnswerTimelineProvider {
    static let kind = "com.ahmedfahim.openuiapple.preview.snapshot"

    func placeholder(in context: Context) -> AnswerEntry {
        do { return try read("Widget") }
        catch {
            return AnswerEntry(date: .now, title: "Cannot load Widget.json",
                               primary: .init(label: "Error", value: error.localizedDescription))
        }
    }

    func getSnapshot(in context: Context, completion: @escaping (AnswerEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AnswerEntry>) -> Void) {
        let entry = placeholder(in: context)
        if case .countdown = entry.visual,
           let tomorrow = Calendar.current.dateInterval(of: .day, for: .now)?.end {
            completion(Timeline(entries: [entry], policy: .after(tomorrow)))
        } else {
            completion(Timeline(entries: [entry], policy: .never))
        }
    }
}

@main
struct PreviewWidgets: WidgetBundle {
    var body: some Widget {
        AnswerWidget<SnapshotProvider>()
        AnswerLiveActivity()
    }
}
#else
@main
struct PreviewApp: App {
    var body: some Scene { WindowGroup { PreviewScreen() } }
}

private struct PreviewScreen: View {
    @State private var entry: AnswerEntry?
    @State private var state: AnswerActivityState?
    @State private var activity: Activity<AnswerActivity>?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let entry {
                    if let state {
                        AnswerActivityView(title: entry.title, state: state)
                            .foregroundStyle(.white).background(.indigo.gradient, in: .rect(cornerRadius: 24))
                        Button(activity == nil ? "Start Live Activity" : "End Live Activity") {
                            if let activity {
                                Task {
                                    await activity.end(nil, dismissalPolicy: .immediate)
                                    self.activity = nil
                                }
                            } else {
                                do {
                                    activity = try Activity.request(attributes: AnswerActivity(title: entry.title),
                                        content: .init(state: state, staleDate: nil))
                                } catch { problem = error.localizedDescription }
                            }
                        }.buttonStyle(.borderedProminent).padding()
                        Text("Lock the simulator to inspect the Live Activity.").foregroundStyle(.secondary)
                    } else {
                        ForEach([WidgetFamily.systemSmall, .systemMedium, .systemLarge], id: \.self) { family in
                            AnswerWidgetView(entry, family: family)
                                .padding().frame(width: family == .systemSmall ? 158 : 330, height: family == .systemLarge ? 330 : 158)
                                .foregroundStyle(.white).background(.indigo.gradient, in: .rect(cornerRadius: 24))
                                .environment(\.colorScheme, .dark)
                        }
                        Text("On the Home Screen, add the OpenUI Preview widget to test system appearance.")
                            .foregroundStyle(.secondary).padding()
                    }
                    VStack(spacing: 12) {
                        ShortcutsLink()
                        Text("Read the saved answer or pass “\(entry.primary.label)” to another action.")
                            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding()
                } else if problem == nil { ProgressView() }
            }
            .padding().navigationTitle(state == nil ? "Widgets" : "Live Activity")
        }
        .task {
            do {
                entry = try SavedAnswer.load()
                if Bundle.main.url(forResource: "Activity", withExtension: "json") != nil {
                    state = try read("Activity")
                    for old in Activity<AnswerActivity>.activities { await old.end(nil, dismissalPolicy: .immediate) }
                }
                WidgetCenter.shared.reloadAllTimelines()
            } catch { problem = error.localizedDescription }
        }
        .alert("Preview failed", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK") {}
        } message: { Text(problem ?? "") }
    }
}
#endif

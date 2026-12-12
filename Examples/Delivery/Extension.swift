import WidgetKit
import SwiftUI
import OpenUIAppleWidgets
struct Provider: AnswerTimelineProvider {
    static let kind = "com.ahmedfahim.delivery.metrics"
    let sample = AnswerEntry(date: .now, title: "Listening room", primary: .init(label: "Listeners", value: "12,480"), secondary: .init(label: "Downloads", value: "4,286"))
    func placeholder(in context: Context) -> AnswerEntry { sample }
    func getSnapshot(in context: Context, completion: @escaping (AnswerEntry) -> Void) { completion(sample) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<AnswerEntry>) -> Void) { completion(Timeline(entries:[sample],policy:.never)) }
}
@main struct Widgets: WidgetBundle {
    var body: some Widget { AnswerWidget<Provider>(); AnswerLiveActivity() }
}

import OpenUIAppleWidgets
import SwiftUI
import WidgetKit

/// A fixed manifest for the demo route. The Live Activity tracks progress separately.
struct DeliveryManifest: AnswerTimelineProvider {
    static let kind = "com.ahmedfahim.delivery.manifest"

    private var entry: AnswerEntry {
        AnswerEntry(
            date: .now, title: "Van 2 · Berlin",
            primary: .init(label: "Stops", value: "4"),
            secondary: .init(label: "Parcels", value: "12")
        )
    }

    func placeholder(in context: Context) -> AnswerEntry { entry }

    func getSnapshot(in context: Context, completion: @escaping (AnswerEntry) -> Void) {
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AnswerEntry>) -> Void) {
        completion(Timeline(entries: [entry], policy: .never))
    }
}

@main
struct DeliveryWidgets: WidgetBundle {
    var body: some Widget {
        AnswerWidget<DeliveryManifest>()
        AnswerLiveActivity()
    }
}

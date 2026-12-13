import AppIntents
import Foundation
import OpenUIAppleWidgets

/// Only the snapshot selected in the Mac playground is available to these actions.
enum SavedAnswer {
    static func load(from bundle: Bundle = .main) throws -> AnswerEntry {
        guard let url = bundle.url(forResource: "Widget", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(AnswerEntry.self, from: Data(contentsOf: url))
    }

    static func summary(_ entry: AnswerEntry) -> String {
        let metrics = [entry.primary, entry.secondary].compactMap { $0 }
        return ([entry.title] + metrics.map { "\($0.label): \($0.value)" }).joined(separator: ". ")
    }
}

struct ReadSavedAnswer: AppIntent {
    static let title: LocalizedStringResource = "Read Saved Answer"
    static let description = IntentDescription("Read the title and metrics selected in the Mac playground.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let summary = SavedAnswer.summary(try SavedAnswer.load())
        return .result(value: summary, dialog: "\(summary)")
    }
}

struct GetPrimaryMetric: AppIntent {
    static let title: LocalizedStringResource = "Get Primary Metric"
    static let description = IntentDescription("Return only the first metric’s displayed value for the next action.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let entry = try SavedAnswer.load()
        return .result(value: entry.primary.value)
    }
}

struct PreviewShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ReadSavedAnswer(),
            phrases: ["Read my saved answer in \(.applicationName)"],
            shortTitle: "Read Saved Answer",
            systemImageName: "speaker.wave.2"
        )
        AppShortcut(
            intent: GetPrimaryMetric(),
            phrases: ["Get the primary metric from \(.applicationName)"],
            shortTitle: "Get Primary Metric",
            systemImageName: "number"
        )
    }
}

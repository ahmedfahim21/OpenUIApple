import OpenUIAppleWidgets
import SwiftUI

/// Add Widget.json from the Mac playground to this watch app's resources.
@main
struct Listening: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Snapshot()
                    .navigationTitle("Snapshot")
            }
        }
    }
}

private struct Snapshot: View {
    @State private var entry: AnswerEntry?
    @State private var problem: String?

    var body: some View {
        Group {
            if let entry {
                VStack(alignment: .leading, spacing: 10) {
                    Label { Text(verbatim: entry.title) } icon: { Image(systemName: "rectangle.grid.1x2") }
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(.mint)
                    metric(entry.primary)
                    if let secondary = entry.secondary { metric(secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .containerBackground(.indigo.gradient, for: .navigation)
                .privacySensitive()
            } else if let problem {
                ScrollView { Text(problem).font(.caption).lineLimit(1).minimumScaleFactor(0.7) }
            } else {
                ProgressView()
            }
        }
        .task {
            do {
                guard let url = Bundle.main.url(forResource: "Widget", withExtension: "json") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                entry = try JSONDecoder().decode(AnswerEntry.self, from: Data(contentsOf: url))
            } catch { problem = "Cannot open Widget.json. " + error.localizedDescription }
        }
    }

    private func metric(_ value: AnswerEntry.Metric) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value.value).font(.title2.monospacedDigit())
            Text(value.label).font(.caption2).foregroundStyle(.secondary)
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .accessibilityElement(children: .combine)
    }
}

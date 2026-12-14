import AppKit
import Charts
import EventKit
import MapKit
import OpenUIApple
import OpenUIAppleWidgets
import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers

extension Studio: NSMenuDelegate {
    func destinationsMenu() -> NSMenu {
        let menu = NSMenu(title: "Use answer")
        menu.delegate = self
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ icon: String, _ action: Selector) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
            return item
        }
        guard canExport else {
            menu.addItem(withTitle: "Waiting for a complete answer", action: nil, keyEquivalent: "")
            return
        }
        if checkpointFields != nil {
            _ = add("Save Session Checkpoint", "bookmark", #selector(saveCheckpoint))
            if checkpoints[sample] != nil {
                _ = add("Restore Session Checkpoint", "arrow.uturn.backward", #selector(restoreCheckpoint))
            }
            menu.addItem(.separator())
        }
        _ = add("Save PDF…", "doc.richtext", #selector(save))
        if !document.widgetMetricLabels.isEmpty {
            _ = add("Preview widget…", "rectangle.3.group", #selector(showWidget))
        }
        for (index, headers) in document.tableHeaders.enumerated() {
            let description = headers.prefix(3).joined(separator: ", ")
            add("Export CSV · " + description, "tablecells", #selector(saveTable(_:))).tag = index
        }
        if document.hasMap {
            do {
                let places = try document.mapItems()
                if !places.isEmpty { menu.addItem(.separator()) }
                for place in places {
                    guard let name = place.name else { continue }
                    add("Open " + name + " in Maps", "map", #selector(openPlace(_:))).representedObject = place
                }
            } catch { NSApp.presentError(error) }
        }
    }

    @objc func openPlace(_ sender: NSMenuItem) {
        guard let place = sender.representedObject as? MKMapItem else { return }
        if !place.openInMaps(launchOptions: nil) { NSApp.presentError(CocoaError(.fileReadUnknown)) }
    }

    @objc func saveTable(_ sender: NSMenuItem) {
        do {
            let data = try document.tableCSV(at: sender.tag)
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.commaSeparatedText]
            panel.nameFieldStringValue = "Table \(sender.tag + 1).csv"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            try data.write(to: url, options: .atomic)
        } catch { NSApp.presentError(error) }
    }

    @objc func showWidget() {
        guard let index = Destination.allCases.firstIndex(of: .widget) else { return }
        targets.selectedSegment = index
        switchTarget()
    }

    func discardPreview() {
        guard let file = previewFile else { return }
        do {
            try FileManager.default.removeItem(at: file.url)
            previewFile = nil
        } catch { NSLog("Quick Look cleanup failed: %@", error.localizedDescription) }
    }

    func showDestination() {
        do {
            let title = liveAnswer ? "Saved answer" : Example.all[sample].title
            let view: AnyView
            switch destination {
            case .activity, .widget:
                let metrics = try document.widgetMetricLabels.map {
                    try document.widgetEntry(title: title, primary: $0).primary
                }
                guard let first = metrics.first else {
                    throw AppleDocument.ExportError.missingMetric("Add a uniquely named Metric in the inspector.")
                }
                let recipe = destination == .widget && !liveAnswer && editor.string == Example.all[sample].source
                    ? WidgetExample(rawValue: title) : nil
                let visual = try recipe?.visual(from: document)
                let dispatch = destination == .activity && !liveAnswer && title == "Dispatch ledger"
                    && editor.string == Example.all[sample].source
                let shipped = dispatch ? try document.value("$sent", as: Double.self) : nil
                let isRun = destination == .activity && metrics.contains { $0.label == "Next stop" }
                view = AnyView(
                    WidgetPreview(
                        title: isRun ? "Van 2 · Next delivery" : title,
                        primary: isRun ? "Next stop" : first.label,
                        secondary: isRun ? "Stops done" : metrics.dropFirst().first?.label ?? "",
                        metrics: metrics, activity: destination == .activity,
                        dispatchProgress: shipped.map { $0.rounded() / 2000 },
                        recipe: recipe, visual: visual, edit: { [weak self] in
                            guard let self, let index = Destination.allCases.firstIndex(of: .app) else { return }
                            self.targets.selectedSegment = index
                            self.switchTarget()
                        }))
            case .event:
                let day = try document.value("$day", as: String.self)
                view = AnyView(CalendarPreview(document: document, title: title, opening: day).id([title, day ?? ""]))
            case .chart:
                guard let headers = document.tableHeaders.first else {
                    throw AppleDocument.ExportError.missingTable
                }
                view = AnyView(TablePlot(title: title, headers: headers, rows: try document.tableRows(at: 0)))
            case .preview:
                guard let pdf = pdf.document else { throw CocoaError(.fileReadCorruptFile) }
                let file = try AnswerPDF(pdf, filename: "Answer.pdf")
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(
                    UUID().uuidString + ".pdf")
                discardPreview()
                let item = try file.write(to: url)
                previewFile = item
                companion.rootView = AnyView(VStack(spacing: 8) {
                    FilePreview(item: item)
                    HStack {
                        Text("Quick Look shows a copy.").foregroundStyle(.secondary)
                        Button(form == nil ? "Review in PDFKit" : "Edit in PDFKit") { [weak self] in
                            guard let self, let index = Destination.allCases.firstIndex(of: .pdf) else { return }
                            self.targets.selectedSegment = index
                            self.switchTarget()
                        }
                    }
                })
                return
            default: return
            }
            companion.rootView = AnyView(
                ScrollView { view.id(UUID()).frame(maxWidth: .infinity).padding(.vertical, 22) })
        } catch {
            companion.rootView = AnyView(
                Text("Cannot preview this answer. " + String(describing: error)).padding())
        }
    }
}

private struct WidgetPreview: View {
    @State var title: String
    @State private var pickingDevice = false
    @State var primary: String
    @State var secondary: String
    let metrics: [AnswerEntry.Metric]
    let activity: Bool
    let dispatchProgress: Double?
    let recipe: WidgetExample?
    let visual: AnswerVisual?
    let edit: () -> Void
    @State private var useVisual = true

    private var entry: AnswerEntry? {
        guard let selected = metrics.first(where: { $0.label == primary }) else { return nil }
        return AnswerEntry(
            date: .now, title: title, primary: selected,
            secondary: metrics.first { $0.label == secondary && secondary != primary },
            visual: useVisual ? visual : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(activity ? "Live Activity preview" : "Widget preview").font(.title2)
                Spacer()
                if recipe != nil {
                    Button("Edit in AppKit", action: edit)
                }
            }
            if let recipe {
                Text(recipe.instruction).foregroundStyle(.secondary)
                if visual != nil {
                    Picker("Layout", selection: $useVisual) {
                        Text(recipe.layout).tag(true)
                        Text("Metrics").tag(false)
                    }.pickerStyle(.segmented)
                }
            }
            if let entry {
                if activity {
                    AnswerActivityView(title: title, state: state(entry))
                        .foregroundStyle(.white)
                        .background(
                            LinearGradient(
                                colors: [.indigo, Color.black], startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 24))
                    Text("Lock Screen content · The iPhone host starts and updates the activity.")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    WidgetSizes(entry: entry)
                }
            }
            controls
        }
        .padding(22).frame(maxWidth: activity ? 560 : 740)
    }

    private func state(_ entry: AnswerEntry) -> AnswerActivityState {
        let stop = entry.primary.label == "Next stop"
        let value = stop ? entry.primary.value : entry.primary.label + " · " + entry.primary.value
        let detail = entry.secondary.map { stop ? $0.value : $0.label + " · " + $0.value } ?? ""
        // Delivery run exposes completed stops as “1 of 4”. Other metrics stay textual.
        if stop, entry.secondary?.label == "Stops done" {
            let parts = detail.components(separatedBy: " of ")
            if parts.count == 2, let done = Int(parts[0]), let total = Int(parts[1]),
               total > 0, (0...total).contains(done) {
                return AnswerActivityState(value: value, detail: "\(done)/\(total)",
                                           progress: Double(done) / Double(total))
            }
        }
        return AnswerActivityState(value: value, detail: detail, progress: dispatchProgress)
    }

    @ViewBuilder private var controls: some View {
        Form {
            TextField("Title", text: $title)
            Picker(useVisual && visual != nil ? "Primary metric for Shortcuts" : "Primary", selection: $primary) {
                ForEach(metrics.map(\.label), id: \.self) { Text(verbatim: $0) }
            }.onChange(of: primary) { old, new in if new == secondary { secondary = old } }
            if metrics.count > 1 {
                Picker("Secondary", selection: $secondary) {
                    Text("None").tag("")
                    ForEach(metrics.map(\.label).filter { $0 != primary }, id: \.self) { Text(verbatim: $0) }
                }
            }
        }.frame(maxWidth: .infinity)
        Text(
            activity
                ? "Export the current value and detail as ActivityKit content state. The title belongs to the fixed attributes."
                : useVisual && visual != nil
                    ? "The snapshot includes the layout data, title, date and selected metrics. Watch and Shortcuts use the metrics."
                    : "Export the title, selected metrics and date for your widget extension."
        )
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        HStack {
            Spacer()
            if activity {
                Link(
                    "Run the iPhone demo",
                    destination: URL(
                        string:
                            "https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/#Run-a-Live-Activity"
                    )!)
            }
            if let entry, FileManager.default.fileExists(atPath: Simulator.script.path),
               NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.dt.Devices") != nil {
                Button("Test in Device Hub…") { pickingDevice = true }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .sheet(isPresented: $pickingDevice) {
                        SimulatorPicker(entry: entry, activity: activity ? state(entry) : nil)
                    }
            }
            Button("Save JSON…", action: save).keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }

    }

    private func save() {
        guard let entry else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = activity ? "Activity.json" : "Widget.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let bytes = try activity ? JSONEncoder().encode(state(entry)) : JSONEncoder().encode(entry)
            try bytes.write(to: url, options: .atomic)
        } catch { NSApp.presentError(error) }
    }
}

private struct FilePreview: NSViewRepresentable {
    let item: SavedAnswer
    func makeNSView(context: Context) -> QLPreviewView { QLPreviewView(frame: .zero, style: .normal) }
    func updateNSView(_ view: QLPreviewView, context: Context) { view.previewItem = item }
}

private struct CalendarPreview: View {
    let document: AppleDocument
    let title: String
    @State private var day = Date()
    @State private var minutes = 60
    @State private var zone = "Europe/London"
    @State private var store = EKEventStore()
    init(document: AppleDocument, title: String, opening: String?) {
        self.document = document
        self.title = title
        if let opening {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "Europe/London")
            formatter.dateFormat = "yyyy-MM-dd"
            if let date = formatter.date(from: opening) { _day = State(initialValue: date.addingTimeInterval(12 * 3600)) }
        }
    }
    private let zones = ["Europe/London", "Europe/Berlin", "America/New_York", "Asia/Kolkata"]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Calendar draft").font(.title2)
            DatePicker("Day", selection: $day, displayedComponents: .date)
                .environment(\.timeZone, TimeZone(identifier: zone)!)
            Picker("Start time zone", selection: $zone) {
                ForEach(zones, id: \.self) { Text($0) }
            }
            Stepper("Duration · \(minutes) minutes", value: $minutes, in: 15...180, step: 15)
            draft
            Text(
                "The start hour comes from $hour in the answer. Editing the draft leaves your calendar untouched."
            )
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.padding(24).frame(maxWidth: 510)
    }

    private func localTime(_ date: Date, in city: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: city)
        formatter.dateFormat = "EEE HH:mm"
        return formatter.string(from: date)
    }

    private func save(_ event: EKEvent) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.calendarEvent]
        panel.nameFieldStringValue = "Meeting.ics"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try CalendarExport.data(for: event).write(to: url, options: .atomic) }
        catch { NSApp.presentError(error) }
    }

    private var draft: some View {
        do {
            let event = try document.meetingDraft(
                in: store, title: title, day: day,
                timeZone: TimeZone(identifier: zone)!, hourBinding: "$hour", minutes: minutes)
            return AnyView(
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Label(title, systemImage: "calendar").font(.title3).foregroundStyle(.indigo)
                        Spacer()
                        Button("Save .ics…") { save(event) }
                    }
                    ForEach(zones, id: \.self) { city in
                        HStack {
                            Text(city.split(separator: "/").last!.replacingOccurrences(of: "_", with: " "))
                            Spacer()
                            Text(localTime(event.startDate, in: city))
                            Text("–")
                            Text(localTime(event.endDate, in: city))
                        }.monospacedDigit()
                    }
                }.padding(22).background(.background, in: RoundedRectangle(cornerRadius: 18)))
        } catch {
            return AnyView(Text("Check the $hour binding and the selected date. " + String(describing: error)))
        }
    }
}

private struct TablePlot: View {
    let title: String
    let headers: [String]
    let rows: [[String]]
    @State private var selected: Int?
    private var columns: [Int] {
        headers.indices.dropFirst().filter { index in
            !rows.isEmpty && rows.allSatisfy { Double($0[index])?.isFinite == true }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(title).font(.title2)
            if let column = selected ?? columns.first {
                if columns.count == 1 {
                    Text(headers[column]).foregroundStyle(.secondary)
                } else {
                    Picker("Measure", selection: Binding(get: { column }, set: { selected = $0 })) {
                        ForEach(columns, id: \.self) { Text(headers[$0]).tag($0) }
                    }.pickerStyle(.segmented)
                }
                Chart(rows.indices, id: \.self) { i in
                    if let value = Double(rows[i][column]) {
                        BarMark(x: .value(headers[column], value), y: .value(headers[0], rows[i][0]))
                            .foregroundStyle(.indigo.gradient)
                            .cornerRadius(5)
                            .annotation(position: .trailing) { Text(rows[i][column]).monospacedDigit() }
                    }
                }.frame(height: 238).padding(26).background(.background, in: RoundedRectangle(cornerRadius: 20))
                Text("The chart follows the first table in your answer. Export its rows from Use answer.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Use a table with a label column and at least one numeric column.")
            }
        }.padding(22).frame(maxWidth: 680)
    }
}

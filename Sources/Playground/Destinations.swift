import AppKit
import MapKit
import OpenUIApple
import OpenUIAppleWidgets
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
        do {
            let title = liveAnswer ? "Saved answer" : Example.all[sample].title
            let metrics = try document.widgetMetricLabels.map {
                try document.widgetEntry(title: title, primary: $0).primary
            }
            guard let first = metrics.first else { return }
            let controller = NSHostingController(rootView: WidgetPreview(
                title: title, primary: first.label, secondary: metrics.dropFirst().first?.label ?? "",
                metrics: metrics, close: { [weak window] in
                    if let sheet = window?.attachedSheet { window?.endSheet(sheet) }
                }))
            let sheet = NSWindow(contentViewController: controller)
            sheet.styleMask = [.titled, .fullSizeContentView]
            sheet.titleVisibility = .hidden
            sheet.titlebarAppearsTransparent = true
            window.beginSheet(sheet)
        } catch { NSApp.presentError(error) }
    }
}

private struct WidgetPreview: View {
    @State var title: String
    @State var primary: String
    @State var secondary: String
    let metrics: [AnswerEntry.Metric]
    let close: () -> Void

    private var entry: AnswerEntry? {
        guard let selected = metrics.first(where: { $0.label == primary }) else { return nil }
        return AnswerEntry(date: .now, title: title, primary: selected,
                           secondary: metrics.first { $0.label == secondary && secondary != primary })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Widget preview").font(.title2)
            if let entry {
                HStack(spacing: 18) {
                    AnswerWidgetView(entry, family: .systemSmall)
                        .padding(16).frame(width: 154, height: 154)
                        .background(.background, in: RoundedRectangle(cornerRadius: 24))
                    AnswerWidgetView(entry, family: .systemMedium)
                        .padding(18).frame(width: 332, height: 154)
                        .foregroundStyle(.white)
                        .background(LinearGradient(colors: [Color(red: 0.13, green: 0.09, blue: 0.36), .indigo],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 24))
                }
            }
            Form {
                TextField("Title", text: $title)
                Picker("Primary", selection: $primary) {
                    ForEach(metrics.map(\.label), id: \.self) { Text(verbatim: $0) }
                }.onChange(of: primary) { old, new in if new == secondary { secondary = old } }
                if metrics.count > 1 {
                    Picker("Secondary", selection: $secondary) {
                        Text("None").tag("")
                        ForEach(metrics.map(\.label).filter { $0 != primary }, id: \.self) { Text(verbatim: $0) }
                    }
                }
            }.frame(maxWidth: .infinity)
            Text("Export a snapshot for your widget extension. Only the title, selected metrics and date are saved.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Close", action: close).keyboardShortcut(.cancelAction)
                Button("Save JSON…", action: save).keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24).frame(width: 552)
    }

    private func save() {
        guard let entry else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Widget.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try JSONEncoder().encode(entry).write(to: url, options: .atomic) }
        catch { NSApp.presentError(error) }
    }
}

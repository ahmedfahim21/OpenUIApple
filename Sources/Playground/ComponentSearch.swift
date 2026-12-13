import AppKit

/// Index saved programs once. Searching never evaluates a program or launches a tool.
struct ComponentSearch {
    let components: [String]
    private let names: [Set<String>]
    private let descriptions: [String]

    init(spec: String) throws {
        struct Schema: Decodable {
            struct Component: Decodable { let signature: String }
            let components: [String: Component]
        }
        let schema = try JSONDecoder().decode(Schema.self, from: Data(spec.utf8))
        components = schema.components.keys.sorted()
        let calls = try Regex(#""(?:[^"\\]|\\.)*"|\b([A-Z]\w*)\s*\("#)
        names = Example.all.map { example in
            Set(example.source.matches(of: calls).compactMap { match -> String? in
                guard let name = match.output[1].substring.map(String.init),
                      schema.components[name] != nil else { return nil }
                return name
            })
        }
        descriptions = Example.all.map { example in
            [example.title, example.request, example.hint,
             WidgetExample(rawValue: example.title)?.layout ?? ""].joined(separator: " ")
        }
    }

    func matches(_ query: String, in samples: [Int]) -> [Int] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return samples }
        let exact = terms.map { term in components.first { $0.caseInsensitiveCompare(term) == .orderedSame } }
        return samples.filter { index in
            terms.indices.allSatisfy { i in
                if let name = exact[i] { return names[index].contains(name) }
                return descriptions[index].localizedStandardContains(terms[i]) ||
                    names[index].contains { $0.localizedStandardContains(terms[i]) }
            }
        }
    }
}

extension Studio: NSSearchFieldDelegate {
    func configureSearch() {
        search.placeholderString = "Find examples"
        search.toolTip = "Search by component or example (⌘F). Click the magnifier to browse components."
        search.delegate = self
        search.sendsSearchStringImmediately = true
        search.target = self
        search.action = #selector(filterGallery)
        updateSearchMenu()
    }

    func updateSearchMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Components", action: nil, keyEquivalent: "")
        for name in index.components {
            let results = index.matches(name, in: availableSamples)
            guard !results.isEmpty else { continue }
            let item = menu.addItem(withTitle: "\(name)  ·  \(results.count)", action: #selector(findComponent(_:)), keyEquivalent: "")
            item.representedObject = name
            item.target = self
        }
        search.searchMenuTemplate = menu
    }

    @objc func findComponent(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        search.stringValue = name
        filterGallery()
    }

    @objc func focusSearch() {
        split.splitViewItems[0].isCollapsed = false
        window.makeFirstResponder(search)
        search.selectText(nil)
    }

    @objc func filterGallery() {
        updatingSidebar = true
        defer { updatingSidebar = false }
        visibleSamples = index.matches(search.stringValue, in: availableSamples)
        sectionLabel.stringValue = search.stringValue.isEmpty ? destination.section :
            (visibleSamples.isEmpty ? "No matching examples" : "\(visibleSamples.count) matching " + (visibleSamples.count == 1 ? "example" : "examples"))
        sampleList.deselectAll(nil)
        sampleList.reloadData()
        if !liveTyped { selectSidebarRow() }
    }

    func checkSearch() {
        let initial = sample
        for component in index.components {
            precondition(!index.matches(component, in: Destination.app.samples).isEmpty, "Missing example for \(component)")
        }
        search.stringValue = "  iNpuT  posters "
        filterGallery()
        precondition(visibleSamples.map { Example.all[$0].title } == ["Print break-even"])
        search.stringValue = "missing-component"
        filterGallery()
        precondition(visibleSamples.isEmpty && sampleList.selectedRow == -1 && sample == initial)
        search.stringValue = ""
        filterGallery()
        precondition(visibleSamples == Destination.app.samples && sampleList.selectedRow == initial)
        precondition(index.matches("Input", in: Destination.pdf.samples).allSatisfy { Example.all[$0].destination == .pdf })
    }
}

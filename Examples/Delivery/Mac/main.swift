import AppKit
import OpenUIApple

// Two independent responses. Updating the checklist never restarts the route query.
@MainActor
final class DispatchWindow: NSObject, NSApplicationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 950, height: 578),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
    let checklist = AnswerView()
    let map = AnswerMap()
    let orders: AppleDocument
    let route: AppleDocument

    override init() {
        do {
            orders = try AppleDocument()
            route = try AppleDocument(components: [], tools: AppleTool.maps())
        } catch { fatalError("Cannot register delivery components: \(error)") }
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let split = NSStackView(views: [checklist, map])
        split.spacing = 0
        split.alignment = .height
        checklist.drawsBackground = false
        checklist.widthAnchor.constraint(equalToConstant: 370).isActive = true
        window.contentView = split
        window.backgroundColor = NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(white: 0.12, alpha: 1) : NSColor(white: 0.955, alpha: 1)
        }
        window.minSize = NSSize(width: 780, height: 480)
        window.title = "Berlin deliveries"
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
        window.makeKey()

        orders.onChange = { [weak self] in
            guard let self else { return }
            checklist.display(orders)
        }
        route.onChange = { [weak self] in
            guard let self else { return }
            map.display(route)
            if let error = route.toolFailures.values.first ?? route.errors.first {
                window.title = "Route unavailable · " + error
            } else if !route.pendingTools.isEmpty {
                window.title = "Berlin deliveries · Finding route…"
            } else {
                window.title = "Berlin deliveries"
            }
        }
        orders.push("""
        $cafe = true
        $books = false
        $clinic = false
        $bakery = false
        count = ($cafe ? 1 : 0) + ($books ? 1 : 0) + ($clinic ? 1 : 0) + ($bakery ? 1 : 0)
        next = !$cafe ? "Café Rosa" : (!$books ? "Bookshop Mitte" : (!$clinic ? "Clinic Prenzlauer Berg" : (!$bakery ? "Bakery Wedding" : "Route complete")))
        left = ($cafe ? 0 : 3) + ($books ? 0 : 1) + ($clinic ? 0 : 6) + ($bakery ? 0 : 2)
        root = Column([Heading("Today’s route"), Text("Van 2   ·   Kreuzberg depot   ·   09:00"), status, stops, summary])
        status = Card([Metric("Next stop", next), Progress(count * 25)])
        stops = Form([Checkbox("Café Rosa", $cafe), Checkbox("Bookshop Mitte", $books), Checkbox("Clinic Prenzlauer Berg", $clinic), Checkbox("Bakery Wedding", $bakery)])
        summary = Row([Card([Metric("Stops done", count + " / 4")]), Card([Metric("Parcels left", left)])])
        """)
        orders.finish()
        route.push("""
        trip = Query("directions", {mode: "driving", stops: [["Depot Kreuzberg", 52.4986, 13.403], ["Café Rosa", 52.507, 13.4249], ["Bookshop Mitte", 52.5265, 13.4011], ["Clinic Prenzlauer Berg", 52.5395, 13.4246], ["Bakery Wedding", 52.5502, 13.3591]]}, {stops: [], path: []})
        root = Route(trip.stops, trip.path)
        """)
        route.finish()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let delegate = DispatchWindow()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}

import AppKit
import MapKit
import OpenUILang

/// Street-level imagery for one point, from MapKit Look Around.
final class LookAroundHost: NSView {
    private let viewer = MKLookAroundViewController()
    private let message = NSTextField(labelWithString: "")
    private var shown: Pin?
    private var request: MKLookAroundSceneRequest?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        let view = viewer.view
        view.translatesAutoresizingMaskIntoConstraints = false
        message.translatesAutoresizingMaskIntoConstraints = false
        message.textColor = .secondaryLabelColor
        addSubview(view)
        addSubview(message)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor), view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor), view.bottomAnchor.constraint(equalTo: bottomAnchor),
            message.centerXAnchor.constraint(equalTo: centerXAnchor), message.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    func update(_ pin: Pin?) {
        guard pin != shown else { return }
        shown = pin
        request?.cancel()
        viewer.scene = nil
        guard let pin else { return }
        setAccessibilityLabel("Street view of " + pin.name)
        message.stringValue = "Loading street view of " + pin.name + "…"
        message.isHidden = false
        let next = MKLookAroundSceneRequest(coordinate: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude))
        request = next
        next.getSceneWithCompletionHandler { [weak self] scene, error in
            let reason = error?.localizedDescription
            nonisolated(unsafe) let found = scene
            Task { @MainActor in
                guard let self, self.shown == pin else { return }
                self.viewer.scene = found
                if found != nil { self.message.isHidden = true }
                else { self.message.stringValue = reason.map { "Street view unavailable: " + $0 } ?? "No street view near " + pin.name }
            }
        }
    }
}

struct MapError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// One leg of a journey from MapKit directions.
struct Leg {
    let seconds: Double
    let meters: Double
    let path: [Pin]
}

/// A map image and the projection that places coordinates on it, origin bottom left.
struct MapPicture {
    let image: CGImage
    let point: (Pin) -> CGPoint
}

/// The MapKit services behind the map tools and PDF map images. Tests substitute offline versions.
@MainActor
struct MapLookup {
    var search: (_ name: String, _ near: String?) async throws -> Pin
    var route: (_ from: Pin, _ to: Pin, _ walking: Bool) async throws -> Leg
    var nearby: (_ query: String, _ center: Pin, _ meters: Double) async throws -> [Pin]
    var snapshot: (_ region: MKCoordinateRegion, _ size: CGSize) async throws -> MapPicture

    static let appleMaps = MapLookup(
        search: { name, near in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = near.map { name + ", " + $0 } ?? name
            let response = try await MKLocalSearch(request: request).start()
            guard let item = response.mapItems.first,
                  let pin = Pin(name: name, latitude: item.placemark.coordinate.latitude, longitude: item.placemark.coordinate.longitude) else {
                throw MapError("No place matches “" + name + "”" + (near.map { " near " + $0 } ?? ""))
            }
            return pin
        },
        route: { from, to, walking in
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: from.coordinate))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: to.coordinate))
            request.transportType = walking ? .walking : .automobile
            guard let route = try await MKDirections(request: request).calculate().routes.first else {
                throw MapError("No route from " + from.name + " to " + to.name)
            }
            let points = route.polyline.points()
            let count = route.polyline.pointCount
            let step = max(1, count / 300)
            var path = stride(from: 0, to: count, by: step).compactMap { i -> Pin? in
                let c = points[i].coordinate
                return Pin(name: "·", latitude: c.latitude, longitude: c.longitude)
            }
            if count > 1, step > 1, let last = Pin(name: "·", latitude: points[count - 1].coordinate.latitude, longitude: points[count - 1].coordinate.longitude) {
                path.append(last)
            }
            return Leg(seconds: route.expectedTravelTime, meters: route.distance, path: path)
        },
        nearby: { query, center, meters in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.resultTypes = .pointOfInterest
            request.region = MKCoordinateRegion(center: center.coordinate, latitudinalMeters: meters * 2, longitudinalMeters: meters * 2)
            let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
            return try await MKLocalSearch(request: request).start().mapItems.compactMap { item in
                let c = item.placemark.coordinate
                guard origin.distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)) <= meters else { return nil }
                return Pin(name: item.name ?? query, latitude: c.latitude, longitude: c.longitude)
            }
        },
        snapshot: { region, size in
            let options = MKMapSnapshotter.Options()
            options.region = region
            options.size = size
            options.appearance = NSAppearance(named: .aqua)
            let shot = try await MKMapSnapshotter(options: options).start()
            guard let image = shot.image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                throw MapError("MapKit returned an empty map image")
            }
            return MapPicture(image: image) { pin in shot.point(for: pin.coordinate) }
        }
    )
}

/// Successful answers kept for the tools' lifetime. Apple Maps throttles apps that repeat requests,
/// and a replayed or edited answer asks for the same places and legs again.
@MainActor
private final class MapMemory {
    var places: [String: Pin] = [:]
    var legs: [String: Leg] = [:]
}

extension MapLookup {
    func remembering() -> MapLookup {
        let memory = MapMemory()
        var copy = self
        copy.search = { name, near in
            let key = name + "|" + (near ?? "")
            if let known = memory.places[key] { return known }
            let found = try await self.search(name, near)
            memory.places[key] = found
            return found
        }
        copy.route = { from, to, walking in
            let key = "\(from.latitude),\(from.longitude)>\(to.latitude),\(to.longitude)|\(walking)"
            if let known = memory.legs[key] { return known }
            let leg = try await self.route(from, to, walking)
            memory.legs[key] = leg
            return leg
        }
        return copy
    }
}

extension Pin {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
    var row: PropValue { .list([.string(name), .number(latitude), .number(longitude)]) }
}

extension AppleTool {
    /// Query tools backed by Apple Maps: `places`, `directions` and `nearby`.
    ///
    /// Register them to let the model name places instead of guessing coordinates, draw real routes
    /// with travel times and find points of interest. Each call sends the place names to Apple Maps,
    /// so register these tools only when that suits your app.
    ///
    /// ```swift
    /// let document = try AppleDocument(components: [], tools: AppleTool.maps())
    /// ```
    ///
    /// - `places` takes `{names, near}` and returns `[[name, latitude, longitude]]` for `Map` and `Route`.
    /// - `directions` takes `{stops, near, mode}`, with stops as names or `[name, latitude, longitude]`
    ///   and mode `driving` or `walking`. It returns `{minutes, km, stops, path, legs}`. Pass `stops` and
    ///   `path` to `Route`. Each leg has `from`, `to`, `minutes` and `km`.
    /// - `nearby` takes `{query, near, meters}` and returns `{pins, rows, count}`, nearest first. Each row
    ///   is `[name, distance]`.
    @MainActor public static func maps() -> [AppleTool] { maps(using: .appleMaps) }

    @MainActor static func maps(using source: MapLookup) -> [AppleTool] {
        let lookup = source.remembering()
        func field(_ args: PropValue, _ key: String) -> PropValue {
            if case .object(let object) = args.kind { return object[key] ?? .null }
            return .null
        }
        func near(_ args: PropValue) -> String? {
            let text = field(args, "near").text
            return text.isEmpty ? nil : text
        }
        /// A stop given as a name to look up or as `[name, latitude, longitude]`.
        func stop(_ value: PropValue, near: String?) async throws -> Pin {
            if let pin = Pin(value) { return pin }
            guard value.isString, !value.text.isEmpty else { throw MapError("Each stop needs a name or [name, latitude, longitude]") }
            return try await lookup.search(value.text, near)
        }
        func rounded(_ value: Double, _ places: Double = 10) -> PropValue { .number((value * places).rounded() / places) }
        let places = AppleTool(name: "places", kind: .query,
                               description: "Coordinates for place names. Args {names: string[], near: string}. Returns [[name, latitude, longitude]]") { args in
            let names = field(args, "names").array
            guard !names.isEmpty, names.count <= 12 else { throw MapError("places needs one to twelve names") }
            var pins: [Pin] = []
            for name in names { pins.append(try await stop(name, near: near(args))) }
            return .list(pins.map(\.row))
        }
        let directions = AppleTool(name: "directions", kind: .query,
                                   description: "Travel route through stops in order. Args {stops: (string | [name, lat, lon])[], near: string, mode: \"driving\" | \"walking\"}. Returns {minutes, km, stops, path, legs: [{from, to, minutes, km}]}") { args in
            let mode = field(args, "mode").text
            guard ["", "driving", "walking"].contains(mode) else { throw MapError("mode must be driving or walking") }
            let given = field(args, "stops").array
            guard (2...10).contains(given.count) else { throw MapError("directions needs two to ten stops") }
            var stops: [Pin] = []
            for value in given { stops.append(try await stop(value, near: near(args))) }
            var legs: [PropValue] = [], path: [Pin] = []
            var seconds = 0.0, meters = 0.0
            for (from, to) in zip(stops, stops.dropFirst()) {
                let leg = try await lookup.route(from, to, mode == "walking")
                seconds += leg.seconds
                meters += leg.meters
                path += leg.path
                legs.append(.record([("from", .string(from.name)), ("to", .string(to.name)),
                                     ("minutes", rounded(leg.seconds / 60, 1)), ("km", rounded(leg.meters / 1000))]))
            }
            return .record([
                ("minutes", rounded(seconds / 60, 1)), ("km", rounded(meters / 1000)),
                ("stops", .list(stops.map(\.row))),
                ("path", .list(path.map { .list([.number($0.latitude), .number($0.longitude)]) })),
                ("legs", .list(legs))
            ])
        }
        let nearby = AppleTool(name: "nearby", kind: .query,
                               description: "Points of interest near a place, nearest first. Args {query: string, near: string | [name, lat, lon], meters: number}. Returns {pins, rows: [[name, distance]], count}") { args in
            let query = field(args, "query").text
            guard !query.isEmpty else { throw MapError("nearby needs a query") }
            let meters = field(args, "meters").number ?? 1000
            guard (50...20_000).contains(meters) else { throw MapError("meters must be from 50 to 20,000") }
            let around = field(args, "near")
            let center = try await stop(around, near: nil)
            let found = try await lookup.nearby(query, center, meters)
                .sorted { $0.location.distance(from: center.location) < $1.location.distance(from: center.location) }
                .prefix(8)
            let formatter = MKDistanceFormatter()
            formatter.unitStyle = .abbreviated
            return .record([
                ("pins", .list(found.map(\.row))),
                ("rows", .list(found.map { .list([.string($0.name), .string(formatter.string(fromDistance: $0.location.distance(from: center.location)))]) })),
                ("count", .number(Double(found.count)))
            ])
        }
        return [places, directions, nearby]
    }
}

extension AppleDocument {
    /// Renders every map in the answer as an image for ``pdf()`` and ``makeForm()``.
    ///
    /// Without this call a printed map lists its coordinates. Call it after the answer finishes and
    /// before creating the PDF. Each map is requested from Apple Maps once, and redrawn only when its
    /// places change.
    ///
    /// ```swift
    /// try await document.snapshotMaps()
    /// let pdf = try document.pdf()
    /// ```
    ///
    /// - Returns: The number of maps fetched by this call. Zero means every map was already ready.
    @discardableResult
    public func snapshotMaps() async throws -> Int { try await snapshotMaps(using: .appleMaps) }

    @discardableResult
    func snapshotMaps(using lookup: MapLookup) async throws -> Int {
        var fetched = 0
        let size = CGSize(width: 516, height: 260)
        for block in blocks where ["Map", "Route", "Area"].contains(block.type) {
            let key = Self.mapKey(block)
            guard mapImages[key] == nil, !block.pins.isEmpty else { continue }
            let line = block.path.isEmpty ? (block.type == "Route" ? block.pins : []) : block.path
            let radius = block.type == "Area" ? block["meters"].number ?? 0 : 0
            let points = block.pins + line
            let lats = points.map(\.latitude), lons = points.map(\.longitude)
            let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2, longitude: (lons.min()! + lons.max()!) / 2)
            var span = MKCoordinateSpan(latitudeDelta: max((lats.max()! - lats.min()!) * 1.4, 0.01), longitudeDelta: max((lons.max()! - lons.min()!) * 1.4, 0.01))
            if radius > 0 {
                let degrees = radius / 111_000 * 2.8
                span = MKCoordinateSpan(latitudeDelta: max(span.latitudeDelta, degrees), longitudeDelta: max(span.longitudeDelta, degrees / cos(center.latitude * .pi / 180)))
            }
            let picture = try await lookup.snapshot(MKCoordinateRegion(center: center, span: span), size)
            mapImages[key] = Self.decorate(picture, size: size, pins: block.pins, line: line, radius: radius)
            fetched += 1
        }
        return fetched
    }

    static func mapKey(_ block: Block) -> String {
        block.type + "|" + block.lines.joined(separator: ";") + "|" + block["path"].description
    }

    /// Draws the route, area and numbered pins over a map image.
    private static func decorate(_ picture: MapPicture, size: CGSize, pins: [Pin], line: [Pin], radius: Double) -> CGImage? {
        let image = picture.image
        let scale = CGFloat(image.width) / size.width
        guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context.scaleBy(x: scale, y: scale)
        let indigo = NSColor.systemIndigo.usingColorSpace(.sRGB)!.cgColor
        if radius > 0, let center = pins.first {
            let middle = picture.point(center)
            let edge = picture.point(Pin(name: "·", latitude: center.latitude + radius / 111_000, longitude: center.longitude)!)
            let r = abs(edge.y - middle.y)
            context.setFillColor(indigo.copy(alpha: 0.14)!)
            context.setStrokeColor(indigo.copy(alpha: 0.7)!)
            context.setLineWidth(2)
            context.addEllipse(in: CGRect(x: middle.x - r, y: middle.y - r, width: r * 2, height: r * 2))
            context.drawPath(using: .fillStroke)
        }
        if line.count > 1 {
            context.setStrokeColor(indigo)
            context.setLineWidth(4)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.addLines(between: line.map(picture.point))
            context.strokePath()
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        for (i, pin) in pins.enumerated() {
            let point = picture.point(pin)
            let dot = CGRect(x: point.x - 10, y: point.y - 10, width: 20, height: 20)
            context.setFillColor(indigo)
            context.fillEllipse(in: dot)
            context.setStrokeColor(.white)
            context.setLineWidth(2)
            context.strokeEllipse(in: dot)
            let number = NSAttributedString(string: "\(i + 1)", attributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.white])
            let fit = number.size()
            number.draw(at: CGPoint(x: point.x - fit.width / 2, y: point.y - fit.height / 2))
        }
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }
}

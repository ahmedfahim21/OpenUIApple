import ActivityKit
import MapKit
import OpenUIAppleWidgets
import SwiftUI

@main
struct DeliveryDemo: App {
    var body: some Scene {
        WindowGroup { DeliveryView() }
    }
}

private struct Stop {
    let name: String
    let parcels: Int
    let coordinate: CLLocationCoordinate2D
}

private struct DeliveryView: View {
    // Matches the synthetic stops in the Mac playground's Delivery run.
    private let stops = [
        Stop(name: "Café Rosa", parcels: 3, coordinate: .init(latitude: 52.507, longitude: 13.4249)),
        Stop(name: "Bookshop Mitte", parcels: 1, coordinate: .init(latitude: 52.5265, longitude: 13.4011)),
        Stop(name: "Clinic Prenzlauer Berg", parcels: 6, coordinate: .init(latitude: 52.5395, longitude: 13.4246)),
        Stop(name: "Bakery Wedding", parcels: 2, coordinate: .init(latitude: 52.5502, longitude: 13.3591))
    ]
    @Environment(\.scenePhase) private var phase
    @State private var activity: Activity<AnswerActivity>?
    @State private var completed = 0
    @State private var busy = false
    @State private var problem: String?

    private var current: Stop? { stops.indices.contains(completed) ? stops[completed] : nil }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Map {
                        ForEach(stops.indices, id: \.self) { index in
                            let stop = stops[index]
                            Marker(stop.name, systemImage: index < completed ? "checkmark" : "\(index + 1).circle.fill",
                                   coordinate: stop.coordinate)
                                .tint(index < completed ? .green : .indigo)
                        }
                    }
                    .mapStyle(.standard(pointsOfInterest: .excludingAll))
                    .frame(height: 226)
                    .listRowInsets(EdgeInsets())
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Van 2", systemImage: "shippingbox")
                            Spacer()
                            Text("\(completed) of \(stops.count) stops").foregroundStyle(.secondary)
                        }
                        ProgressView(value: Double(completed), total: Double(stops.count)).tint(.indigo)
                    }.padding(.vertical, 6)
                }
                Section("Delivery order") {
                    ForEach(stops.indices, id: \.self) { index in
                        let stop = stops[index]
                        HStack(spacing: 12) {
                            Image(systemName: index < completed ? "checkmark.circle.fill" : "\(index + 1).circle")
                                .font(.title2)
                                .foregroundStyle(index < completed ? Color.green : Color.indigo)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(stop.name)
                                Text(stop.parcels == 1 ? "1 parcel" : "\(stop.parcels) parcels")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if index == completed { Text("Next").font(.caption).foregroundStyle(.indigo) }
                        }.padding(.vertical, 3).accessibilityElement(children: .combine)
                    }
                }
                if let problem { Text(problem).foregroundStyle(.red) }
            }
            .navigationTitle("Berlin deliveries")
            .safeAreaInset(edge: .bottom) {
                VStack {
                    Button {
                        if let activity { advance(activity, end: false) } else { start() }
                    } label: {
                        Text(activity == nil ? (current == nil ? "Start another run" : "Start delivery run") :
                            (current.map { "Complete " + $0.name } ?? "Finish run"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large).tint(.indigo)
                    if let activity {
                        Button("End early", role: .destructive) { advance(activity, end: true) }
                    }
                }
                .disabled(busy).padding().background(.regularMaterial)
            }
            .onChange(of: phase, initial: true) { _, next in
                guard next == .active, !busy else { return }
                activity = Activity<AnswerActivity>.activities.first { $0.activityState == .active }
                if let name = activity?.content.state.value,
                   let index = stops.firstIndex(where: { $0.name == name }) { completed = index }
            }
        }
    }

    private func content(_ index: Int) -> ActivityContent<AnswerActivity.ContentState> {
        let state = AnswerActivity.ContentState(value: index < stops.count ? stops[index].name : "Run complete",
                                                detail: "\(index)/\(stops.count)",
                                                progress: Double(index) / Double(stops.count))
        return ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
    }

    private func start() {
        do {
            activity = try Activity.request(attributes: AnswerActivity(title: "Van 2 · Next delivery"), content: content(0))
            completed = 0
            problem = nil
        } catch { problem = error.localizedDescription }
    }

    private func advance(_ run: Activity<AnswerActivity>, end: Bool) {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            if !end { completed += 1 }
            if end || current == nil {
                await run.end(end ? nil : content(completed), dismissalPolicy: .immediate)
                activity = nil
                if end { completed = 0 }
            } else {
                await run.update(content(completed))
            }
        }
    }
}

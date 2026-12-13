import AppKit
import OpenUIAppleWidgets
import SwiftUI

struct Simulator: Identifiable, Equatable {
    let id: UUID
    let name: String
    let platform: String
    let version: String
    let booted: Bool

    static func available(_ data: Data, activity: Bool) throws -> [Simulator] {
        struct Device: Decodable {
            let udid: UUID
            let name, state, deviceTypeIdentifier: String
        }
        struct Inventory: Decodable { let devices: [String: [Device]] }
        let inventory = try JSONDecoder().decode(Inventory.self, from: data)
        var result = [Simulator]()
        for (runtime, devices) in inventory.devices {
            let parts = runtime.split(separator: ".").last?.split(separator: "-") ?? []
            guard parts.count >= 2, let major = Int(parts[1]) else { continue }
            let platform = String(parts[0])
            for device in devices {
                let type = device.deviceTypeIdentifier.split(separator: ".").last
                let phone = type?.hasPrefix("iPhone-") == true
                let pad = type?.hasPrefix("iPad-") == true
                let watch = type?.hasPrefix("Apple-Watch-") == true
                guard (platform == "iOS" && major >= 17 && (phone || (pad && !activity))) ||
                    (platform == "watchOS" && watch && major >= 10 && !activity) else { continue }
                result.append(.init(id: device.udid, name: device.name, platform: platform,
                                    version: parts.dropFirst().joined(separator: "."), booted: device.state == "Booted"))
            }
        }
        return result.sorted { $0.booted != $1.booted ? $0.booted : $0.name < $1.name }
    }

    static let script = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("scripts/simulator.sh")

    private static func run(_ path: String, _ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw NSError(domain: "Simulator", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: String(decoding: output.suffix(1500), as: UTF8.self)])
        }
        return output
    }

    static func discover(activity: Bool) async throws -> [Simulator] {
        let data = try run("/usr/bin/xcrun", ["simctl", "list", "devices", "available", "--json"])
        return try available(data, activity: activity)
    }

    func launch(_ entry: AnswerEntry, activity: AnswerActivityState?) async throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer {
            do { try files.removeItem(at: directory) }
            catch { NSLog("Simulator cleanup failed: %@", error.localizedDescription) }
        }
        try JSONEncoder().encode(entry).write(to: directory.appendingPathComponent("Widget.json"))
        if let activity {
            try JSONEncoder().encode(activity).write(to: directory.appendingPathComponent("Activity.json"))
        }
        _ = try Self.run("/bin/bash", [Self.script.path, id.uuidString, platform, directory.path])
        _ = try Self.run("/usr/bin/open", ["-b", "com.apple.dt.Devices"])
    }
}

struct SimulatorPicker: View {
    let entry: AnswerEntry
    let activity: AnswerActivityState?
    @Environment(\.dismiss) private var dismiss
    @State private var devices: [Simulator] = []
    @State private var selection: UUID?
    @State private var status: String? = "Finding simulators…"
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Test in Device Hub", systemImage: "iphone.and.arrow.forward").font(.title2)
            Text("Install OpenUI Preview with “\(entry.title)” and the selected metrics. The snapshot stays on the simulator until replaced or the app is removed.")
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !devices.isEmpty {
                Picker("Simulator", selection: $selection) {
                    ForEach(devices) { device in
                        Text("\(device.name) · \(device.platform) \(device.version)").tag(Optional(device.id))
                    }
                }.disabled(status != nil)
            }
            if let status { HStack { ProgressView().controlSize(.small); Text(status) } }
            if let problem { ScrollView { Text(problem).textSelection(.enabled) }.frame(maxHeight: 120) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).disabled(status != nil)
                if let device = devices.first(where: { $0.id == selection }) {
                    Button("Run") {
                        status = "Building and launching on \(device.name)…"
                        problem = nil
                        Task {
                            do {
                                try await device.launch(entry, activity: activity)
                                dismiss()
                            } catch { problem = error.localizedDescription; status = nil }
                        }
                    }.keyboardShortcut(.defaultAction).disabled(status != nil)
                }
            }
        }.padding(24).frame(width: 460)
        .task {
            do {
                devices = try await Simulator.discover(activity: activity != nil)
                selection = devices.first?.id
                if devices.isEmpty { problem = "Install a compatible simulator runtime in Xcode Settings." }
            } catch { problem = error.localizedDescription }
            status = nil
        }
    }
}

import SwiftUI
import AppKit
import Foundation

// MARK: - Data Models

struct TMDestination: Identifiable {
    let id: String
    let name: String
    let kind: String
    let mountPoint: String?
}

struct TMSnapshot: Identifiable {
    let id: String
    let name: String
    var date: Date?
    
    init(name: String) {
        self.id = name
        self.name = name
        // Parse date from com.apple.TimeMachine.2024-03-28-195107.local
        let components = name.split(separator: ".")
        if components.count >= 3 {
            let dateString = String(components[2])
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd-HHmmss"
            self.date = formatter.date(from: dateString)
        }
    }
}

// MARK: - TM Utility

class TMManager: ObservableObject {
    @Published var destinations: [TMDestination] = []
    @Published var localSnapshots: [TMSnapshot] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    init() {
        refreshAll()
    }

    func refreshAll() {
        isLoading = true
        errorMessage = nil
        
        DispatchQueue.global(qos: .userInitiated).async {
            let dests = self.fetchDestinations()
            let snaps = self.fetchLocalSnapshots()
            
            DispatchQueue.main.async {
                self.destinations = dests
                self.localSnapshots = snaps
                self.isLoading = false
            }
        }
    }

    private func fetchDestinations() -> [TMDestination] {
        let pipe = Pipe()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        proc.arguments = ["destinationinfo", "-X"]
        proc.standardOutput = pipe
        
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            
            if let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
               let destArray = plist["Destinations"] as? [[String: Any]] {
                return destArray.compactMap { dict in
                    guard let id = dict["ID"] as? String,
                          let name = dict["Name"] as? String else { return nil }
                    return TMDestination(
                        id: id,
                        name: name,
                        kind: dict["Kind"] as? String ?? "Unknown",
                        mountPoint: dict["Mount Point"] as? String
                    )
                }
            }
        } catch {
            print("Error fetching destinations: \(error)")
        }
        return []
    }

    private func fetchLocalSnapshots() -> [TMSnapshot] {
        let pipe = Pipe()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        proc.arguments = ["listlocalsnapshots", "/"]
        proc.standardOutput = pipe
        
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            
            if let output = String(data: data, encoding: .utf8) {
                let lines = output.split(separator: "\n")
                return lines.compactMap { line in
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if trimmed.hasPrefix("com.apple.TimeMachine") {
                        return TMSnapshot(name: trimmed)
                    }
                    return nil
                }
            }
        } catch {
            print("Error fetching snapshots: \(error)")
        }
        return []
    }
    
    func startBackup() {
        DispatchQueue.global(qos: .userInitiated).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
            proc.arguments = ["startbackup"]
            try? proc.run()
            proc.waitUntilExit()
            self.refreshAll()
        }
    }
}

// MARK: - Views

struct DestinationRow: View {
    let dest: TMDestination
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "externaldrive.fill")
                    .foregroundColor(.blue)
                Text(dest.name)
                    .font(.headline)
            }
            Text("Kind: \(dest.kind)")
                .font(.caption)
                .foregroundColor(.secondary)
            if let mp = dest.mountPoint {
                Text("Mount: \(mp)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Text("ID: \(dest.id)")
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.secondary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05))
        .cornerRadius(8)
    }
}

struct SnapshotRow: View {
    let snap: TMSnapshot
    
    var body: some View {
        HStack {
            Image(systemName: "clock.arrow.circlepath")
                .foregroundColor(.orange)
            VStack(alignment: .leading) {
                Text(snap.name)
                    .font(.system(size: 11, design: .monospaced))
                if let date = snap.date {
                    Text("\(date, style: .date) \(date, style: .time)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct ContentView: View {
    @StateObject private var tmManager = TMManager()
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading) {
                    Text("Time Machine Inspector")
                        .font(.title2)
                        .bold()
                    Text("Monitor destinations and snapshots")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: { tmManager.refreshAll() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(tmManager.isLoading)
                
                Button("Backup Now") {
                    tmManager.startBackup()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            
            Divider()
            
            HStack(alignment: .top, spacing: 0) {
                // Destinations
                VStack(alignment: .leading) {
                    Text("Destinations")
                        .font(.headline)
                        .padding(.bottom, 8)
                    
                    if tmManager.destinations.isEmpty {
                        Text("No destinations found.")
                            .foregroundColor(.secondary)
                    } else {
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach(tmManager.destinations) { dest in
                                    DestinationRow(dest: dest)
                                }
                            }
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                
                Divider()
                
                // Snapshots
                VStack(alignment: .leading) {
                    Text("Local Snapshots (/)")
                        .font(.headline)
                        .padding(.bottom, 8)
                    
                    if tmManager.localSnapshots.isEmpty {
                        Text("No local snapshots found.")
                            .foregroundColor(.secondary)
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(tmManager.localSnapshots) { snap in
                                    SnapshotRow(snap: snap)
                                    Divider()
                                }
                            }
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(width: 700, height: 500)
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var popover: NSPopover!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "clock.badge.checkmark", accessibilityDescription: "Time Machine Inspector")
            button.action = #selector(togglePopover)
            button.target = self
        }

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 700, height: 500)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: ContentView())
        self.popover = popover

        NSApp.setActivationPolicy(.accessory)
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}

@main
struct TimeMachineInspectorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

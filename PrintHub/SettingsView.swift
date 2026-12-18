import AppKit
import PrintHubKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: PrintHubModel
    @ObservedObject var timer: PrintTimerModel
    @State private var name: String = ""
    @State private var host: String = ""
    @AppStorage(NotificationManager.enabledKey) private var notificationsEnabled = true
    @State private var launchAtLogin = false
    @State private var loginItemError: String?
    @State private var availableUpdate: AvailableUpdate?
    @State private var isCheckingForUpdates = false
    @State private var updateMessage: String?

    var body: some View {
        Form {
            if let printer = model.selectedPrinter {
                Section("Printer") {
                    TextField("Name", text: $name)
                        .textFieldStyle(.roundedBorder)
                    TextField("IP address or hostname", text: $host)
                        .textFieldStyle(.roundedBorder)

                    HStack {
                        Text(printer.name)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(model.selectedSession?.stateLabel ?? "Not connected")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Camera") {
                    Text("K2 cameras use the bundled go2rtc helper and WebRTC playback. The first frame can take a few seconds.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Button("Open Printer Web UI") {
                        guard let url = URL(string: "http://\(host):4408/") else { return }
                        NSWorkspace.shared.open(url)
                    }

                    Spacer()

                    Button("Save and Reconnect") {
                        model.updatePrinter(id: printer.id, name: name, host: host)
                    }
                    .keyboardShortcut(.defaultAction)
                }
            } else {
                Section("Printers") {
                    Text("Add a printer from the main window.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Notifications") {
                Toggle("Print complete, error, and paused alerts", isOn: $notificationsEnabled)
                Button("Test Notification") {
                    NotificationManager.requestAuthorization()
                    NotificationManager.postTest()
                }
            }

            Section("Print Timer") {
                Toggle("Notify when the print timer finishes", isOn: $timer.notifyWhenFinished)
                Button("Test Timer Notification") {
                    PrintTimerNotifications.sendTestNotification()
                }
            }

            Section("Startup") {
                Toggle("Launch PrintHub at login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { setLaunchAtLogin($0) }
                ))

                if let loginItemError {
                    Text(loginItemError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if SMAppService.mainApp.status == .requiresApproval {
                    HStack {
                        Text("Approve PrintHub in System Settings → General → Login Items.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Login Items") {
                            SMAppService.openSystemSettingsLoginItems()
                        }
                        .controlSize(.small)
                    }
                }
            }

            Section("Updates") {
                LabeledContent("Version", value: currentVersion)

                HStack {
                    Button(isCheckingForUpdates ? "Checking…" : "Check for Updates") {
                        checkForUpdates()
                    }
                    .disabled(isCheckingForUpdates)

                    Spacer()

                    if let update = availableUpdate {
                        Button("Download \(update.version)") {
                            NSWorkspace.shared.open(update.url)
                        }
                    }
                }

                if let update = availableUpdate {
                    Text("Version \(update.version) is available.")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else if let updateMessage {
                    Text(updateMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("Checks the GitHub releases for frankt2012/PrintHub.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(20)
        .frame(width: 470)
        .onAppear {
            sync()
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
        .onChange(of: model.selectedID) { _, _ in
            sync()
        }
    }

    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }

            launchAtLogin = SMAppService.mainApp.status == .enabled
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func checkForUpdates() {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        updateMessage = nil
        availableUpdate = nil

        Task { @MainActor in
            defer { isCheckingForUpdates = false }
            do {
                if let update = try await UpdateChecker.latestRelease() {
                    availableUpdate = update
                } else {
                    updateMessage = "PrintHub is up to date."
                }
            } catch {
                updateMessage = "Couldn't check for updates. \(error.localizedDescription)"
            }
        }
    }

    private func sync() {
        name = model.selectedPrinter?.name ?? ""
        host = model.selectedPrinter?.host ?? ""
    }
}

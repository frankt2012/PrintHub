import AppKit
import SwiftUI
import PrintHubKit

struct ContentView: View {
    @ObservedObject var model: PrintHubModel
    @Environment(\.openWindow) private var openWindow
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var showInspector = true
    @State private var focusMode = false
    @State private var showAddPrinter = false

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            if let session = model.selectedSession {
                PrinterDetailView(session: session, showInspector: $showInspector)
            } else {
                emptyState
            }
        }
        .navigationTitle("PrintHub")
        .sheet(isPresented: $showAddPrinter) {
            AddPrinterView(existingHosts: Set(model.printers.map(\.host))) { name, host in
                model.addPrinter(name: name, host: host)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    openWindow(id: "print-timer")
                } label: {
                    Label("Print Timer", systemImage: "clock")
                        .help("Print Timer: calculate when a print will finish")
                }
                .help("Print Timer: calculate when a print will finish")
                .accessibilityLabel("Print Timer")

                Button {
                    toggleFocusMode()
                } label: {
                    Label(
                        focusMode ? "Show Controls" : "Focus Camera",
                        systemImage: focusMode ? "sidebar.left" : "rectangle.expand.vertical"
                    )
                    .help(focusMode ? "Show Controls: reveal the sidebar and inspector" : "Focus Camera: hide the sidebar and inspector to enlarge the camera")
                }
                .help(focusMode ? "Show Controls: reveal the sidebar and inspector" : "Focus Camera: hide the sidebar and inspector to enlarge the camera")
                .accessibilityLabel(focusMode ? "Show Controls" : "Focus Camera")

                Button {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                } label: {
                    Label("Full Screen", systemImage: "arrow.up.left.and.arrow.down.right")
                        .help("Full Screen: expand the PrintHub window to fill the display")
                }
                .help("Full Screen: expand the PrintHub window to fill the display")
                .accessibilityLabel("Full Screen")

                Button {
                    model.selectedSession?.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .help("Refresh: ask the printer for its latest state")
                }
                .help("Refresh: ask the printer for its latest state")
                .accessibilityLabel("Refresh")

                Button {
                    model.selectedSession?.reconnect()
                } label: {
                    Label("Reconnect", systemImage: "bolt.horizontal")
                        .help("Reconnect: restart the printer connection and camera stream")
                }
                .help("Reconnect: restart the printer connection and camera stream")
                .accessibilityLabel("Reconnect")
            }
        }
    }

    private func toggleFocusMode() {
        focusMode.toggle()
        withAnimation(.easeInOut(duration: 0.2)) {
            columnVisibility = focusMode ? .detailOnly : .all
            showInspector = !focusMode
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $model.selectedID) {
                Section("Printers") {
                    if model.printers.isEmpty {
                        Text("No printers")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(model.printers) { printer in
                            Group {
                                if let session = model.sessions[printer.id] {
                                    PrinterRow(session: session)
                                } else {
                                    Text(printer.name)
                                }
                            }
                            .tag(printer.id)
                            .contextMenu {
                                Button("Remove Printer", role: .destructive) {
                                    model.removePrinter(id: printer.id)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack {
                Button {
                    showAddPrinter = true
                } label: {
                    Label("Add Printer", systemImage: "plus")
                }
                Spacer()
            }
            .padding(12)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "printer.fill")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)
            Text("No printer selected")
                .font(.title3.weight(.semibold))
            Text("Add a Creality printer to get started.")
                .foregroundStyle(.secondary)
            Button("Add Printer") {
                showAddPrinter = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PrinterRow: View {
    @ObservedObject var session: PrinterSession

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(stateColor)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 3) {
                Text(session.name)
                    .font(.system(.body, weight: .medium))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(session.stateLabel)
                    if let progress = session.snapshot.progress, session.snapshot.isPrinting {
                        Text("·")
                        Text("\(Int(progress))%")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            if session.connection.isLive {
                ProgressView(
                    value: session.snapshot.progress ?? 0,
                    total: 100
                )
                .progressViewStyle(.linear)
                .frame(width: 36)
            }
        }
        .padding(.vertical, 4)
    }

    private var stateColor: Color {
        switch session.connection {
        case .live:
            switch session.snapshot.derivedState {
            case .printing, .processing: return .teal
            case .paused: return .orange
            case .error: return .red
            case .complete: return .blue
            default: return .gray
            }
        case .connecting: return .orange
        case .offline: return .red
        case .idle: return .gray
        }
    }
}


struct AddPrinterView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var discovery = PrinterDiscovery()
    @State private var name = "K2 Plus"
    @State private var host = ""

    let existingHosts: Set<String>
    let onAdd: (String, String) -> Void

    init(existingHosts: Set<String> = [], onAdd: @escaping (String, String) -> Void) {
        self.existingHosts = existingHosts
        self.onAdd = onAdd
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Add Printer")
                    .font(.title2.weight(.semibold))
                Text("Nearby Creality printers appear automatically. You can also enter an IP address.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            nearbySection

            Divider()

            manualSection

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") {
                    onAdd(name, host)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 500)
        .onAppear { discovery.start() }
        .onDisappear { discovery.stop() }
    }

    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("Nearby Printers", systemImage: "bonjour")
                    .font(.headline)
                Spacer()
                if discovery.isSearching {
                    ProgressView()
                        .controlSize(.small)
                }
                Button {
                    discovery.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Search again")
            }

            if !discovery.printers.isEmpty {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(discovery.printers) { printer in
                            DiscoveredPrinterRow(
                                printer: printer,
                                isAdded: existingHosts.contains(printer.host)
                            ) {
                                onAdd(printer.suggestedName, printer.host)
                                dismiss()
                            }
                        }
                    }
                }
                .frame(maxHeight: 220)
            } else if discovery.isSearching {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Looking for printers on your network…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            } else if let error = discovery.errorText {
                Text(error)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("No printers found. Make sure the printer is on the same network, or enter its address below.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var manualSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Manual Entry")
                .font(.headline)
            Text("Enter the printer's IP address or hostname if it doesn't appear above.")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Name")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("K2 Plus", text: $name)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("IP address or hostname")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("192.168.1.50", text: $host)
                    .textFieldStyle(.roundedBorder)
            }
        }
    }
}

private struct DiscoveredPrinterRow: View {
    let printer: DiscoveredPrinter
    let isAdded: Bool
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "printer.fill")
                .foregroundStyle(.secondary)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(printer.suggestedName)
                    .font(.body.weight(.medium))
                Text(printer.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isAdded {
                Text("Added")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Button("Add", action: onAdd)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(8)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }
}

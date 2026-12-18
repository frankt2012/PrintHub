import AppKit
import PrintHubKit
import SwiftUI

/// The Print Timer window: follows the selected printer while it is printing,
/// otherwise shows the manual PrintClock-style calculator.
struct PrintTimerView: View {
    @ObservedObject var model: PrintTimerModel
    @ObservedObject var hub: PrintHubModel

    var body: some View {
        if let session = hub.selectedSession {
            PrintTimerSessionView(model: model, session: session)
        } else {
            PrintTimerManualView(model: model)
        }
    }
}

private struct PrintTimerSessionView: View {
    @ObservedObject var model: PrintTimerModel
    @ObservedObject var session: PrinterSession

    var body: some View {
        if session.snapshot.isPrinting {
            SyncedPrintTimerView(session: session)
        } else {
            PrintTimerManualView(model: model)
        }
    }
}

private struct SyncedPrintTimerView: View {
    @ObservedObject var session: PrinterSession
    @State private var copied = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let snapshot = session.snapshot
            let isPaused = snapshot.derivedState == .paused
            let left = snapshot.leftTime
            let elapsed = snapshot.elapsedTime
            let total: TimeInterval? = {
                guard let left else { return nil }
                return (elapsed ?? 0) + left
            }()
            let progress: Double = {
                if let value = snapshot.progress { return min(max(value / 100, 0), 1) }
                guard let total, total > 0, let left else { return 0 }
                return min(max((total - left) / total, 0), 1)
            }()
            let finish = left.map { now.addingTimeInterval($0) }

            VStack(alignment: .leading, spacing: 16) {
                header
                resultCard(
                    now: now,
                    snapshot: snapshot,
                    isPaused: isPaused,
                    left: left,
                    total: total,
                    progress: progress,
                    finish: finish
                )
                Text("Synced with \(session.name) while printing. The manual timer returns when the printer is idle.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(22)
            .frame(width: 470)
            .background {
                LinearGradient(
                    colors: [
                        Color(nsColor: .windowBackgroundColor),
                        Color.accentColor.opacity(0.08)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 46, height: 46)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text("Print Timer")
                    .font(.title2.weight(.semibold))
                Text("Synced with \(session.name)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    private func resultCard(
        now: Date,
        snapshot: PrinterSnapshot,
        isPaused: Bool,
        left: TimeInterval?,
        total: TimeInterval?,
        progress: Double,
        finish: Date?
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    isPaused ? "Paused" : "Finishes at",
                    systemImage: isPaused ? "pause.circle" : "flag.checkered"
                )
                .font(.headline)

                Spacer()

                if let finish, !isPaused {
                    Button {
                        copy(finish)
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .font(.callout)
                    .foregroundStyle(Color.accentColor)
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .help("Copy the finish date and time")
                }
            }

            if let left {
                if isPaused {
                    Text("Paused")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.orange)
                    Text(PrintTime.countdownText(remaining: left))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else if let finish {
                    Text(PrintTime.clockText(for: finish))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())

                    HStack(spacing: 6) {
                        Text(PrintTime.dayText(for: finish, relativeTo: now))
                        if let total {
                            Text("·")
                                .foregroundStyle(.tertiary)
                            Text("\(PrinterSnapshot.formatDuration(total)) print")
                        }
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }

                VStack(spacing: 7) {
                    ProgressView(value: progress)
                        .tint(Color.accentColor)

                    HStack {
                        Text(isPaused ? "Remaining" : PrintTime.countdownText(remaining: left))
                        if let name = snapshot.fileName {
                            Text("·")
                                .foregroundStyle(.tertiary)
                            Text(name)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(Int(progress * 100))%")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Waiting for the printer to report remaining time…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.regularMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.accentColor.opacity(0.16),
                                    Color.accentColor.opacity(0.03)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(0.20))
                }
        }
    }

    private func copy(_ date: Date) {
        let text = date.formatted(
            .dateTime
                .weekday(.wide)
                .month(.wide)
                .day()
                .year()
                .hour()
                .minute()
        )

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        withAnimation(.easeOut(duration: 0.15)) {
            copied = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.easeOut(duration: 0.2)) {
                copied = false
            }
        }
    }
}

import AppKit
import PrintHubKit
import SwiftUI

struct PrintTimerMenuSection: View {
    @ObservedObject var model: PrintTimerModel
    let session: PrinterSession?

    var body: some View {
        if let session {
            SessionTimerMenuSection(model: model, session: session)
        } else {
            ManualTimerMenuSection(model: model)
        }
    }
}

private struct SessionTimerMenuSection: View {
    @ObservedObject var model: PrintTimerModel
    @ObservedObject var session: PrinterSession

    var body: some View {
        if session.snapshot.isPrinting {
            SyncedTimerMenuSection(session: session)
        } else {
            ManualTimerMenuSection(model: model)
        }
    }
}

private struct ManualTimerMenuSection: View {
    @ObservedObject var model: PrintTimerModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()

            HStack(spacing: 6) {
                Label("Print Timer", systemImage: "clock")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button("Open") {
                    openWindow(id: "print-timer")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.link)
                .controlSize(.small)
            }

            if model.hasDuration {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = context.date
                    let remaining = model.finish.timeIntervalSince(now)
                    let progress = PrintTime.progress(start: model.start, finish: model.finish, now: now)
                    let isDone = remaining <= 0

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(PrintTime.clockText(for: model.finish))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Spacer()
                            Text(isDone ? "Done" : PrintTime.countdownText(remaining: remaining))
                                .font(.caption)
                                .foregroundStyle(isDone ? .green : .secondary)
                        }

                        ProgressView(value: progress)
                            .tint(Color.accentColor)

                        Text("\(PrintTime.dayText(for: model.finish, relativeTo: now)) · \(PrintTime.durationText(hours: model.hours, minutes: model.minutes))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("No print timer set.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct SyncedTimerMenuSection: View {
    @ObservedObject var session: PrinterSession
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()

            HStack(spacing: 6) {
                Label("Print Timer", systemImage: "clock")
                    .font(.subheadline.weight(.medium))
                Text("Synced")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.teal)
                Spacer()
                Button("Open") {
                    openWindow(id: "print-timer")
                    NSApp.activate(ignoringOtherApps: true)
                }
                .buttonStyle(.link)
                .controlSize(.small)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                let snapshot = session.snapshot
                let isPaused = snapshot.derivedState == .paused
                let left = snapshot.leftTime
                let progress: Double = {
                    if let value = snapshot.progress { return min(max(value / 100, 0), 1) }
                    let total = (snapshot.elapsedTime ?? 0) + (left ?? 0)
                    guard total > 0, let left else { return 0 }
                    return min(max((total - left) / total, 0), 1)
                }()
                let finish = left.map { now.addingTimeInterval($0) }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        if isPaused {
                            Text("Paused")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundStyle(.orange)
                        } else if let finish {
                            Text(PrintTime.clockText(for: finish))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        } else {
                            Text("—")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                        }
                        Spacer()
                        if let left {
                            Text(PrintTime.countdownText(remaining: left))
                                .font(.caption)
                                .foregroundStyle(isPaused ? .orange : .secondary)
                        }
                    }

                    ProgressView(value: progress)
                        .tint(Color.accentColor)

                    Text(snapshot.fileName ?? "Printing")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

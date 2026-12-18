import AppKit
import PrintHubKit
import SwiftUI

struct PrintTimerMenuSection: View {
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

import AppKit
import Foundation
import PrintHubKit

enum PrintTimerStartMode: String, CaseIterable, Identifiable {
    case now = "Now"
    case custom = "Custom"

    var id: String { rawValue }
}

struct QuickPrintDuration: Identifiable {
    let label: String
    let hours: Int
    let minutes: Int

    var id: String { label }

    static let presets: [QuickPrintDuration] = [
        QuickPrintDuration(label: "30m", hours: 0, minutes: 30),
        QuickPrintDuration(label: "1h", hours: 1, minutes: 0),
        QuickPrintDuration(label: "2h", hours: 2, minutes: 0),
        QuickPrintDuration(label: "4h", hours: 4, minutes: 0),
        QuickPrintDuration(label: "8h", hours: 8, minutes: 0)
    ]
}

/// Shared state for the Print Timer window and the menu bar summary.
@MainActor
final class PrintTimerModel: ObservableObject {
    static let notifyWhenFinishedKey = "printTimerNotifyWhenFinished"

    private enum Keys {
        static let hours = "printTimerHours"
        static let minutes = "printTimerMinutes"
        static let startMode = "printTimerStartMode"
        static let anchor = "printTimerAnchor"
        static let customStart = "printTimerCustomStart"
    }

    @Published var hours: Int {
        didSet {
            defaults.set(hours, forKey: Keys.hours)
            reanchorIfNeeded()
            scheduleNotification()
        }
    }

    @Published var minutes: Int {
        didSet {
            defaults.set(minutes, forKey: Keys.minutes)
            reanchorIfNeeded()
            scheduleNotification()
        }
    }

    @Published var startMode: PrintTimerStartMode {
        didSet {
            defaults.set(startMode.rawValue, forKey: Keys.startMode)
            if startMode == .now {
                anchor = .now
            }
            scheduleNotification()
        }
    }

    @Published var anchor: Date {
        didSet {
            defaults.set(anchor, forKey: Keys.anchor)
        }
    }

    @Published var customStart: Date {
        didSet {
            defaults.set(customStart, forKey: Keys.customStart)
            scheduleNotification()
        }
    }

    @Published var notifyWhenFinished: Bool {
        didSet {
            defaults.set(notifyWhenFinished, forKey: Self.notifyWhenFinishedKey)
            scheduleNotification()
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.hours = defaults.integer(forKey: Keys.hours)
        self.minutes = defaults.integer(forKey: Keys.minutes)

        let savedMode = PrintTimerStartMode(rawValue: defaults.string(forKey: Keys.startMode) ?? "") ?? .now
        self.startMode = savedMode
        self.anchor = defaults.object(forKey: Keys.anchor) as? Date ?? .now
        self.customStart = defaults.object(forKey: Keys.customStart) as? Date ?? .now
        self.notifyWhenFinished = defaults.object(forKey: Self.notifyWhenFinishedKey) as? Bool ?? true

        let savedDuration = PrintTime.duration(hours: hours, minutes: minutes)
        let savedStart = savedMode == .now ? anchor : customStart
        let isActivePrint = savedDuration > 0
            && savedStart.addingTimeInterval(savedDuration) > .now

        if !isActivePrint {
            anchor = .now
            customStart = .now
            defaults.set(anchor, forKey: Keys.anchor)
            defaults.set(customStart, forKey: Keys.customStart)
            defaults.set(hours, forKey: Keys.hours)
            defaults.set(minutes, forKey: Keys.minutes)
            defaults.set(startMode.rawValue, forKey: Keys.startMode)
        }

        PrintTimerNotifications.configure()

        if isActivePrint {
            scheduleNotification()
        } else {
            PrintTimerNotifications.cancel()
        }
    }

    var start: Date {
        startMode == .now ? anchor : customStart
    }

    var duration: TimeInterval {
        PrintTime.duration(hours: hours, minutes: minutes)
    }

    var hasDuration: Bool {
        duration > 0
    }

    var finish: Date {
        start.addingTimeInterval(duration)
    }

    func setDuration(hours: Int, minutes: Int) {
        self.hours = hours
        self.minutes = minutes
    }

    func resetToNow() {
        anchor = .now
        scheduleNotification()
    }

    func refreshNotifications() {
        scheduleNotification()
    }

    func copyFinishTime() {
        let text = finish.formatted(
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
    }

    private func reanchorIfNeeded() {
        if startMode == .now {
            anchor = .now
        }
    }

    private func scheduleNotification() {
        guard notifyWhenFinished, hasDuration else {
            PrintTimerNotifications.cancel()
            return
        }

        let finish = self.finish
        PrintTimerNotifications.schedule(
            finish: finish,
            title: "Print finished",
            body: "Your print should be finished at \(PrintTime.clockText(for: finish))."
        )
    }
}

# 0004 — PrintClock merged into PrintHub

## Status

Accepted for 0.4.0. The standalone PrintClock app stays available until the
PrintHub build has been tested, then it will be retired.

## Context

PrintClock is a small macOS utility that turns a slicer print time into a
finish time, countdown, and notification. PrintHub already owns the menu bar,
notifications, and printer status, so maintaining two menu-bar apps for the
same workflow adds friction.

## Decision

Move PrintClock's macOS features into PrintHub:

- A separate **Print Timer** window with print-time entry, quick presets,
  start-now/custom start, finish time, countdown, progress, copy-finish-time,
  and remembered duration
- A compact finish-time summary in the PrintHub menu bar popover
- Automatic live sync with the selected printer while it is printing; manual
  entry returns when the printer is idle
- A timer-finished notification using its own identifier
- Launch at login and a manual GitHub release update check in PrintHub Settings

The timer is an independent planning calculator. It does not read or write
printer state and does not affect an active print.

## Consequences

- PrintHub becomes the single app for printer monitoring and print-time planning.
- The timer notification is separate from print-complete/error notifications.
- Existing PrintClock preferences are not automatically migrated; the timer
  remembers its duration from first use in PrintHub.
- The standalone PrintClock release and repository can be archived after the
  PrintHub version is verified.

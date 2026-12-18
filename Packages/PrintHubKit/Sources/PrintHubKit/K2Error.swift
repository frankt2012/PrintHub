import Foundation

/// Human-readable meaning for a K2 / CFS error reported on port 9999.
public struct K2Error: Equatable, Sendable {
    public let code: String
    public let title: String
    public let fix: String

    public init(code: String, title: String, fix: String) {
        self.code = code
        self.title = title
        self.fix = fix
    }
}

/// Decodes the error keys and messages Creality sends in the `err` object.
public enum K2ErrorDecoder {
    private static let known: [String: (title: String, fix: String)] = [
        "FR2834": ("CFS Filament Feeding Timeout", "Check spool tangles, PTFE bends, and ensure the filament tip is cut cleanly at 45°."),
        "FR2835": ("CFS Filament Feed Resistance / Jam", "Inspect the CFS hub and extruder entry sensor for broken filament or debris."),
        "FR2836": ("CFS Filament Retract / Unload Failed", "Verify the filament cutter blade cut cleanly; manually release the extruder latch and pull the stuck tail."),
        "FR2849": ("Filament Runout / Break Detected", "Replace the spool or clear the broken piece in the PTFE tube, then resume."),
        "FO2831": ("CFS Communication / Connection Lost", "Check the 485 data cable between the printer and CFS; power-cycle the CFS if needed."),
        "CM2784": ("CFS Buffer / Motor Overload", "Check for a tangled spool, a warped cardboard spool rim, or a kinked PTFE tube."),
        "CM2785": ("CFS Extruder Filament Not Detected", "Verify the extruder hall sensor and push filament manually until the sensor triggers."),
        "CM2788": ("CFS Cutter Did Not Reset", "Check the toolhead cutter lever for a stuck filament stub or debris."),
        "CM2789": ("Waste Chute / Poop Blockage", "Clear purged filament from the rear waste chute and wiper silicone pad."),
        "TC2841": ("Chamber Heater Thermal Anomaly", "Ensure the chamber door and lid are closed and the chamber circulation fan is spinning."),
        "TC2842": ("Chamber Temperature Sensor Fault", "Check the chamber thermistor wiring or restart the Klipper firmware."),
        "TE2564": ("Nozzle Not Heating as Expected", "Check the silicone sock, nozzle thermistor seating, and ceramic heater connector."),
        "KEY2564": ("Extruder Heating Fault", "Check the hotend thermistor and heater connection and silicone sock."),
        "KEY2509": ("Bed Heating Fault", "Check the heated bed thermistor and AC bed SSR wiring."),
        "XS2001": ("Homing / Endstop Trigger Fault", "Check for obstructions on the X/Y rails or build plate, then re-home."),
        "XS2002": ("Z-Axis / Strain Gauge Probe Fault", "Clean the nozzle tip and build plate surface before re-running leveling.")
    ]

    private static let codeRegex = try! NSRegularExpression(
        pattern: "(FR\\d{4}|FO\\d{4}|CM\\d{4}|TC\\d{4}|TE\\d{4}|XS\\d{4}|KEY\\d{4})",
        options: [.caseInsensitive]
    )

    public static func decode(key: String?, value: String?) -> K2Error? {
        let rawKey = normalise(key)
        let rawValue = normalise(value)
        guard !rawKey.isEmpty || !rawValue.isEmpty else { return nil }

        if let entry = known[rawKey] {
            return K2Error(code: rawKey, title: entry.title, fix: entry.fix)
        }

        let combined = "\(rawKey) \(rawValue)"
        if let hit = firstCode(in: combined), let entry = known[hit] {
            return K2Error(code: hit, title: entry.title, fix: entry.fix)
        }

        let code = rawKey.isEmpty ? (firstCode(in: rawValue) ?? "ERR") : rawKey
        if code.hasPrefix("FR") || code.hasPrefix("FO") {
            return K2Error(
                code: code,
                title: "CFS Filament / Feed Error",
                fix: "Inspect CFS spool seating, PTFE routing, and the extruder filament sensor, then clear the error."
            )
        }
        if code.hasPrefix("CM") {
            return K2Error(
                code: code,
                title: "CFS Motion / Buffer Error",
                fix: "Check the filament cutter lever, CFS buffer slider, and waste chute for jams."
            )
        }
        if code.hasPrefix("TC") || code.hasPrefix("TE") {
            return K2Error(
                code: code,
                title: "Thermal / Heater Error",
                fix: "Verify heaters, thermistors, and the chamber door and fans before restarting."
            )
        }
        if code.hasPrefix("XS") {
            return K2Error(
                code: code,
                title: "Motion / Sensor Homing Error",
                fix: "Check axes and the build plate for obstructions, then home all axes."
            )
        }

        return K2Error(
            code: code,
            title: rawValue.isEmpty ? "K2 Printer Error" : rawValue,
            fix: "Check the printer touchscreen and Klipper console for details, then clear the error."
        )
    }

    private static func normalise(_ raw: String?) -> String {
        raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
    }

    private static func firstCode(in text: String) -> String? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = codeRegex.firstMatch(in: text, range: range),
              let matchRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[matchRange]).uppercased()
    }
}

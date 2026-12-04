import Foundation
import PlimsollDomain

public enum UsageParseError: Error, Equatable {
    case badEnvelope(String)
}

public enum UsageParser {
    /// Validates the `claude -p "/usage" --output-format json` envelope and builds a snapshot.
    public static func snapshot(fromEnvelope data: Data, now: Date = .now) throws -> UsageSnapshot {
        struct Envelope: Decodable {
            let is_error: Bool
            let subtype: String
            let local_command: String?
            let result: String?
            let credential_expires_at: String?
        }
        let envelope: Envelope
        do {
            envelope = try JSONDecoder().decode(Envelope.self, from: data)
        } catch {
            throw UsageParseError.badEnvelope("not a JSON envelope: \(error)")
        }
        guard !envelope.is_error, envelope.subtype == "success", envelope.local_command == "usage",
              let text = envelope.result else {
            throw UsageParseError.badEnvelope(
                "is_error=\(envelope.is_error) subtype=\(envelope.subtype) local_command=\(envelope.local_command ?? "nil")")
        }
        return UsageSnapshot(
            windows: windows(in: text, now: now),
            capturedAt: now,
            credentialExpiresAt: envelope.credential_expires_at.flatMap(parseISO8601))
    }

    /// Returns every window line that parses; lines that don't are skipped, never zero-filled.
    public static func windows(in text: String, now: Date = .now) -> [UsageWindow] {
        // `·` is U+00B7 MIDDLE DOT, not a hyphen.
        guard let regex = try? Regex(
            #"^Current (session|week)(?:\s*\(([^)]+)\))?:\s*(\d+(?:\.\d+)?)%\s*used"#
            + #"(?:\s*·\s*resets\s+(.+?)\s+at\s+(\d{1,2}(?::\d{2})?\s?[ap]m)\s*\(([^)]+)\))?"#)
        else { return [] }

        return text.split(whereSeparator: \.isNewline).compactMap { rawLine -> UsageWindow? in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard let m = try? regex.prefixMatch(in: line),
                  let period = m.output[1].substring,
                  let percentText = m.output[3].substring, let percent = Double(percentText),
                  let day = m.output[4].substring, let time = m.output[5].substring,
                  let zone = m.output[6].substring,
                  let resetsAt = resolveReset(day: String(day), time: String(time), zoneID: String(zone), now: now)
            else { return nil }

            let scope = m.output[2].substring.map(String.init)
            switch (period, scope) {
            case ("session", _):
                return UsageWindow(kind: .session5h, modelName: nil, usedPercent: percent, resetsAt: resetsAt)
            case ("week", "all models"):
                return UsageWindow(kind: .weekAll, modelName: nil, usedPercent: percent, resetsAt: resetsAt)
            case ("week", let model?):
                return UsageWindow(kind: .weekModel, modelName: model, usedPercent: percent, resetsAt: resetsAt)
            default:
                return nil
            }
        }
    }

    /// Resolves e.g. ("Dec 7", "10:59am", "America/Los_Angeles") to an absolute date.
    /// The string has no year, so try this year, next, then last, and keep the first within [-1h, +11d] of now.
    static func resolveReset(day: String, time: String, zoneID: String, now: Date) -> Date? {
        guard let zone = TimeZone(identifier: zoneID) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")   // never the system locale
        formatter.timeZone = zone                              // the account's zone, not the viewer's
        formatter.isLenient = false
        formatter.dateFormat = "MMM d yyyy h:mma"

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let year = calendar.component(.year, from: now)
        var clock = time.replacingOccurrences(of: " ", with: "").uppercased()
        if !clock.contains(":") { clock.insert(contentsOf: ":00", at: clock.index(clock.endIndex, offsetBy: -2)) }   // "5AM" -> "5:00AM"

        for candidate in [year, year + 1, year - 1] {
            // Non-lenient parsing returns nil for Feb 29 on a non-leap year instead of rolling over.
            guard let date = formatter.date(from: "\(day) \(candidate) \(clock)") else { continue }
            let offset = date.timeIntervalSince(now)
            if offset >= -3_600 && offset <= 11 * 86_400 { return date }
        }
        return nil
    }

    private static func parseISO8601(_ string: String) -> Date? {
        (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string))
            ?? (try? Date.ISO8601FormatStyle().parse(string))
    }
}

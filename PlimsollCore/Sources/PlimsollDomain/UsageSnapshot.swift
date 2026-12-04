import Foundation

/// Everything known about usage at one moment. This is also the only data shared with the widget.
public struct UsageSnapshot: Codable, Equatable, Sendable {
    public static let staleAfter: TimeInterval = 15 * 60

    public let windows: [UsageWindow]
    public let capturedAt: Date
    public let credentialExpiresAt: Date?

    public init(windows: [UsageWindow], capturedAt: Date, credentialExpiresAt: Date?) {
        self.windows = windows
        self.capturedAt = capturedAt
        self.credentialExpiresAt = credentialExpiresAt
    }

    public func window(_ kind: UsageWindow.Kind) -> UsageWindow? {
        windows.first { $0.kind == kind }
    }

    /// The window the menu bar shows: the one closest to its limit.
    public func highestWindow(at date: Date) -> UsageWindow? {
        windows.max { $0.percent(at: date) < $1.percent(at: date) }
    }

    /// A quit app stops writing, so data this old gets dimmed.
    public func isStale(at date: Date) -> Bool {
        date.timeIntervalSince(capturedAt) >= Self.staleAfter
    }

    /// True when the credential expires in under 7 days.
    public func credentialExpiresSoon(now: Date = .now) -> Bool {
        guard let credentialExpiresAt else { return false }
        return credentialExpiresAt.timeIntervalSince(now) < 7 * 86_400
    }

    /// Moments the display changes without new data: each reset (drops to 0%) and the stale point (dims).
    public func displayChangeDates(after now: Date) -> [Date] {
        let dates = [now] + windows.map(\.resetsAt) + [capturedAt.addingTimeInterval(Self.staleAfter)]
        return Set(dates.filter { $0 >= now }).sorted()
    }
}

extension UsageSnapshot {
    /// Realistic numbers for previews and the widget placeholder.
    public static func sample(at now: Date = .now) -> UsageSnapshot {
        UsageSnapshot(
            windows: [
                UsageWindow(kind: .session5h, modelName: nil, usedPercent: 42, resetsAt: now.addingTimeInterval(2 * 3_600)),
                UsageWindow(kind: .weekAll, modelName: nil, usedPercent: 13, resetsAt: now.addingTimeInterval(3 * 86_400)),
                UsageWindow(kind: .weekModel, modelName: "Fable", usedPercent: 3, resetsAt: now.addingTimeInterval(3 * 86_400)),
            ],
            capturedAt: now,
            credentialExpiresAt: nil)
    }
}

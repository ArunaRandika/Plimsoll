import Foundation

/// Decides when the app should ask WidgetKit to reload. WidgetKit budgets background reloads,
/// so only reload when a whole percent or reset time changed, and at most once per interval.
public struct WidgetReloadPolicy: Sendable {
    private let minimumInterval: TimeInterval
    private var lastReload = Date.distantPast
    private var lastSignature: [String] = []

    public init(minimumInterval: TimeInterval = 60) {
        self.minimumInterval = minimumInterval
    }

    /// Returns true and records the reload if one is due. A throttled change is picked up on a later call.
    public mutating func shouldReload(for snapshot: UsageSnapshot, at now: Date) -> Bool {
        let signature = snapshot.windows.map {
            "\($0.kind)|\($0.modelName ?? "")|\($0.percent(at: snapshot.capturedAt))|\($0.resetsAt.timeIntervalSince1970)"
        }
        guard now.timeIntervalSince(lastReload) >= minimumInterval, signature != lastSignature else { return false }
        lastSignature = signature
        lastReload = now
        return true
    }
}

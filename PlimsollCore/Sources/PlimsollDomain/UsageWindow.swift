import Foundation

/// One usage limit, e.g. the 5-hour session or the weekly cap.
public struct UsageWindow: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case session5h, weekAll, weekModel }

    public let kind: Kind
    public let modelName: String?     // e.g. "Fable", parsed from the text
    public let usedPercent: Double
    public let resetsAt: Date         // absolute; timezone already resolved

    public init(kind: Kind, modelName: String?, usedPercent: Double, resetsAt: Date) {
        self.kind = kind
        self.modelName = modelName
        self.usedPercent = usedPercent
        self.resetsAt = resetsAt
    }

    /// Whole percent as displayed; 0 once the reset time has passed, even before a refetch.
    public func percent(at date: Date = .now) -> Int {
        resetsAt <= date ? 0 : Int(usedPercent.rounded())
    }

    public func level(at date: Date = .now) -> UsageLevel {
        UsageLevel(percent: percent(at: date))
    }
}

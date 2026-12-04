import Foundation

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
}

public struct UsageSnapshot: Codable, Equatable, Sendable {
    public let windows: [UsageWindow]
    public let capturedAt: Date
    public let credentialExpiresAt: Date?

    public init(windows: [UsageWindow], capturedAt: Date, credentialExpiresAt: Date?) {
        self.windows = windows
        self.capturedAt = capturedAt
        self.credentialExpiresAt = credentialExpiresAt
    }

    public static let staleAfter: TimeInterval = 15 * 60

    /// A quit app stops writing, so data this old gets dimmed.
    public func isStale(at date: Date) -> Bool {
        date.timeIntervalSince(capturedAt) >= Self.staleAfter
    }

    /// True when the credential expires in under 7 days.
    public func credentialExpiresSoon(now: Date = .now) -> Bool {
        guard let credentialExpiresAt else { return false }
        return credentialExpiresAt.timeIntervalSince(now) < 7 * 86_400
    }
}

public enum PlimsollPaths {
    /// The user's real home. Inside a sandboxed extension `NSHomeDirectory()` is the container, so ask passwd.
    public static var realHome: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    /// The only file shared with the widget; it reads this via a home-relative-path entitlement.
    public static var snapshotFile: URL {
        realHome.appendingPathComponent("Library/Application Support/Plimsoll/widget/snapshot.json")
    }
}

public enum SnapshotCodec {
    public static func encode(_ snapshot: UsageSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(snapshot)
    }

    public static func decode(_ data: Data) throws -> UsageSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(UsageSnapshot.self, from: data)
    }
}

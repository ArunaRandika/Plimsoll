import Foundation
import PlimsollDomain

/// The JSON file the app writes and the widget reads, via a read-only home-relative-path entitlement.
public struct SnapshotFileStore: SnapshotStoring {
    public static var defaultFile: URL {
        UserHome.url.appending(path: "Library/Application Support/Plimsoll/widget/snapshot.json")
    }

    public let fileURL: URL

    public init(fileURL: URL = Self.defaultFile) {
        self.fileURL = fileURL
    }

    public func save(_ snapshot: UsageSnapshot) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encode(snapshot).write(to: fileURL, options: .atomic)   // temp file + rename: never a half file
    }

    public func load() -> UsageSnapshot? {
        try? Self.decode(Data(contentsOf: fileURL))
    }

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

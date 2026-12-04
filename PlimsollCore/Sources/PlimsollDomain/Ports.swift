/// Where usage numbers come from. The app uses the `claude` CLI; previews use canned data.
public protocol UsageFetching: Sendable {
    func fetchSnapshot() async throws -> UsageSnapshot
}

/// Where the snapshot shared with the widget lives.
public protocol SnapshotStoring: Sendable {
    func save(_ snapshot: UsageSnapshot) throws
    func load() -> UsageSnapshot?
}

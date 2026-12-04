#if DEBUG
import PlimsollDomain

/// Canned data so previews never run `claude` or touch the real snapshot file.
nonisolated struct PreviewUsageFetcher: UsageFetching {
    func fetchSnapshot() async throws -> UsageSnapshot { .sample() }
}

nonisolated struct PreviewSnapshotStore: SnapshotStoring {
    let snapshot: UsageSnapshot?
    func save(_ snapshot: UsageSnapshot) {}
    func load() -> UsageSnapshot? { snapshot }
}

extension UsageViewModel {
    static var preview: UsageViewModel {
        UsageViewModel(fetcher: PreviewUsageFetcher(), store: PreviewSnapshotStore(snapshot: .sample()), reloadWidgets: {})
    }
}
#endif

import Foundation
import PlimsollDomain
import PlimsollStorage
import WidgetKit

/// Reads the snapshot the app writes. No subprocess, no network: the extension is sandboxed.
struct UsageTimelineProvider: TimelineProvider {
    var store: any SnapshotStoring = SnapshotFileStore()

    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: .now, snapshot: .sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        let snapshot = store.load()
        completion(UsageEntry(date: .now, snapshot: context.isPreview ? snapshot ?? .sample() : snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let now = Date.now
        let snapshot = store.load()
        // Entries at each reset (ring drops to 0% without the app) and at the stale point (widget dims).
        let dates = snapshot?.displayChangeDates(after: now) ?? [now]
        let entries = dates.map { UsageEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

import Foundation
import PlimsollDomain
import WidgetKit

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot?

    var isStale: Bool { snapshot?.isStale(at: date) ?? true }
}

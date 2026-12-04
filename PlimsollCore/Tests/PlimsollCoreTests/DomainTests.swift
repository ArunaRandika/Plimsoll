import Foundation
import Testing
import PlimsollDomain

@Suite struct UsageWindowTests {
    @Test func percentRoundsOnceAndRollsOverAtReset() {
        let window = UsageWindow(kind: .session5h, modelName: nil, usedPercent: 49.6, resetsAt: iso("2026-12-04T08:19:00Z"))
        #expect(window.percent(at: iso("2026-12-04T08:18:59Z")) == 50)
        #expect(window.percent(at: iso("2026-12-04T08:19:00Z")) == 0)
    }

    @Test(arguments: [(0, UsageLevel.low), (49, .low), (50, .moderate), (74, .moderate),
                      (75, .high), (89, .high), (90, .critical), (100, .critical)])
    func levelThresholds(percent: Int, expected: UsageLevel) {
        #expect(UsageLevel(percent: percent) == expected)
    }

    @Test func levelUsesRoundedPercent() {
        // 49.6 shows as 50%, so it must also be colored as 50%.
        let window = UsageWindow(kind: .weekAll, modelName: nil, usedPercent: 49.6, resetsAt: iso("2026-12-07T18:59:00Z"))
        #expect(window.level(at: fixtureNow) == .moderate)
    }
}

@Suite struct UsageSnapshotTests {
    let snapshot = UsageSnapshot(
        windows: [
            UsageWindow(kind: .session5h, modelName: nil, usedPercent: 92, resetsAt: iso("2026-12-04T08:19:00Z")),
            UsageWindow(kind: .weekAll, modelName: nil, usedPercent: 13, resetsAt: iso("2026-12-07T18:59:00Z")),
        ],
        capturedAt: fixtureNow, credentialExpiresAt: nil)

    @Test func staleExactlyAtFifteenMinutes() {
        #expect(!snapshot.isStale(at: fixtureNow.addingTimeInterval(899)))
        #expect(snapshot.isStale(at: fixtureNow.addingTimeInterval(UsageSnapshot.staleAfter)))
    }

    @Test func highestWindowAccountsForPassedResets() {
        #expect(snapshot.highestWindow(at: fixtureNow)?.kind == .session5h)
        // After the session resets it shows 0%, so the weekly window is the highest.
        #expect(snapshot.highestWindow(at: iso("2026-12-04T09:00:00Z"))?.kind == .weekAll)
    }

    @Test func displayChangeDatesCoverResetsAndStalePoint() {
        #expect(snapshot.displayChangeDates(after: fixtureNow) == [
            fixtureNow,
            fixtureNow.addingTimeInterval(UsageSnapshot.staleAfter),
            iso("2026-12-04T08:19:00Z"),
            iso("2026-12-07T18:59:00Z"),
        ])
    }

    @Test func displayChangeDatesDropPastAndDuplicateDates() {
        let later = iso("2026-12-05T00:00:00Z")
        #expect(snapshot.displayChangeDates(after: later) == [later, iso("2026-12-07T18:59:00Z")])
    }
}

@Suite struct WidgetReloadPolicyTests {
    func snapshot(_ percent: Double) -> UsageSnapshot {
        UsageSnapshot(windows: [UsageWindow(kind: .session5h, modelName: nil, usedPercent: percent,
                                            resetsAt: iso("2026-12-04T08:19:00Z"))],
                      capturedAt: fixtureNow, credentialExpiresAt: nil)
    }

    /// Feeds (percent, seconds after start) pairs through one policy and returns its decisions.
    func decisions(_ steps: [(Double, TimeInterval)]) -> [Bool] {
        var policy = WidgetReloadPolicy()
        return steps.map { policy.shouldReload(for: snapshot($0.0), at: fixtureNow.addingTimeInterval($0.1)) }
    }

    @Test func reloadsOnFirstSnapshotThenOnlyOnChange() {
        // 10.4 still shows as 10%, so it isn't a change.
        #expect(decisions([(10, 0), (10, 120), (10.4, 180), (11, 240)]) == [true, false, false, true])
    }

    @Test func throttledChangeIsPickedUpLater() {
        #expect(decisions([(10, 0), (20, 30), (20, 60)]) == [true, false, true])
    }
}

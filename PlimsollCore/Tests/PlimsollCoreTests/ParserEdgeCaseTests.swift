import Foundation
import Testing
import PlimsollDomain
@testable import PlimsollCLI

@Suite struct ParserEdgeCaseTests {
    @Test(arguments: [
        ("UTC", "2026-12-07T10:59:00Z"),
        ("America/Argentina/Buenos_Aires", "2026-12-07T13:59:00Z"),
        ("Etc/GMT+5", "2026-12-07T15:59:00Z"),
    ])
    func anyIANAZoneParses(zone: String, expected: String) {
        let text = "Current week (all models): 13% used · resets Dec 7 at 10:59am (\(zone))"
        #expect(UsageParser.windows(in: text, now: fixtureNow).map(\.resetsAt) == [iso(expected)])
    }

    @Test(arguments: ["12am", "12 am"])
    func hourOnlyTime(time: String) {
        let text = "Current session: 2% used · resets Dec 4 at \(time) (America/Los_Angeles)"
        #expect(UsageParser.windows(in: text, now: fixtureNow).map(\.resetsAt) == [iso("2026-12-04T08:00:00Z")])
    }
}

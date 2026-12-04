import Foundation
import Testing
@testable import PlimsollCore

let fixture = """
You are currently using your subscription to power your Claude Code usage

Current session: 2% used · resets Dec 4 at 12:19am (America/Los_Angeles)
Current week (all models): 13% used · resets Dec 7 at 10:59am (America/Los_Angeles)
Current week (Fable): 3% used · resets Dec 7 at 10:59am (America/Los_Angeles)

What's contributing to your usage?
Approximate · sessions on this machine only · shares overlap

Last 24h · 49 requests · 3 sessions
  63%  Turn off skills you don't use · 19k tokens per request
  Top MCP servers: claude.ai Figma 6%

Last 7d · 49 requests · 3 sessions
  63%  Turn off skills you don't use · 19k tokens per request
  Top MCP servers: claude.ai Figma 6%
"""

/// 2026-12-04 10:00 in Colombo, i.e. Dec 3 20:30 in Los Angeles.
let fixtureNow = iso("2026-12-04T04:30:00Z")

func iso(_ s: String) -> Date { try! Date.ISO8601FormatStyle().parse(s) }

func envelope(isError: Bool = false, subtype: String = "success", command: String? = "usage",
              result: String? = fixture, expires: String? = "2026-12-09T00:00:00Z") -> Data {
    var json: [String: Any] = ["is_error": isError, "subtype": subtype, "total_cost_usd": 0]
    json["local_command"] = command
    json["result"] = result
    json["credential_expires_at"] = expires
    return try! JSONSerialization.data(withJSONObject: json)
}

@Suite struct FixtureTests {
    @Test func parsesAllThreeWindows() {
        let windows = UsageParser.windows(in: fixture, now: fixtureNow)
        #expect(windows == [
            UsageWindow(kind: .session5h, modelName: nil, usedPercent: 2, resetsAt: iso("2026-12-04T08:19:00Z")),
            UsageWindow(kind: .weekAll, modelName: nil, usedPercent: 13, resetsAt: iso("2026-12-07T18:59:00Z")),
            UsageWindow(kind: .weekModel, modelName: "Fable", usedPercent: 3, resetsAt: iso("2026-12-07T18:59:00Z")),
        ])
    }

    @Test func validEnvelopeBuildsSnapshot() throws {
        let snapshot = try UsageParser.snapshot(fromEnvelope: envelope(), now: fixtureNow)
        #expect(snapshot.windows.count == 3)
        #expect(snapshot.capturedAt == fixtureNow)
        #expect(snapshot.credentialExpiresAt == iso("2026-12-09T00:00:00Z"))
        #expect(snapshot.credentialExpiresSoon(now: fixtureNow))
        #expect(!snapshot.credentialExpiresSoon(now: iso("2026-11-01T00:00:00Z")))
    }

    @Test(arguments: [
        envelope(isError: true),
        envelope(subtype: "error_during_execution"),
        envelope(command: "cost"),
        envelope(command: nil),
        envelope(result: nil),
        Data("not json".utf8),
    ])
    func rejectsBadEnvelopes(data: Data) {
        #expect(throws: UsageParseError.self) { try UsageParser.snapshot(fromEnvelope: data) }
    }

    @Test func missingCredentialExpiryIsNil() throws {
        let snapshot = try UsageParser.snapshot(fromEnvelope: envelope(expires: nil), now: fixtureNow)
        #expect(snapshot.credentialExpiresAt == nil)
        #expect(!snapshot.credentialExpiresSoon(now: fixtureNow))
    }
}

@Suite struct GotchaTests {
    // 1. The zone in the string is the account's; the instant must not depend on the viewer.
    @Test func timezoneResolvesForColomboViewer() throws {
        let date = try #require(UsageParser.resolveReset(
            day: "Dec 7", time: "10:59am", zoneID: "America/Los_Angeles", now: fixtureNow))
        var style = Date.VerbatimFormatStyle(
            format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits) \(timeZone: .iso8601(.short))",
            timeZone: TimeZone(identifier: "Asia/Colombo")!, calendar: Calendar(identifier: .gregorian))
        style.locale = Locale(identifier: "en_US_POSIX")
        #expect(date.formatted(style) == "2026-12-08 00:29 +0530")
    }

    // 2. No year in the string.
    @Test func yearRollsForwardAcrossNewYear() {
        let now = iso("2026-12-30T12:00:00Z")
        #expect(UsageParser.resolveReset(day: "Jan 2", time: "9:00am", zoneID: "America/Los_Angeles", now: now)
                == iso("2027-01-02T17:00:00Z"))
    }

    @Test func yearRollsBackForJustPassedReset() {
        // Jan 1 00:30 LA; reset was 31 minutes ago, last year.
        let now = iso("2027-01-01T08:30:00Z")
        #expect(UsageParser.resolveReset(day: "Dec 31", time: "11:59pm", zoneID: "America/Los_Angeles", now: now)
                == iso("2027-01-01T07:59:00Z"))
    }

    @Test func feb29ResolvesOnLeapYear() {
        let now = iso("2028-02-25T12:00:00Z")
        #expect(UsageParser.resolveReset(day: "Feb 29", time: "9:00am", zoneID: "America/Los_Angeles", now: now)
                == iso("2028-02-29T17:00:00Z"))
    }

    @Test func feb29DoesNotRollOverOnNonLeapYear() {
        let now = iso("2027-02-25T12:00:00Z")
        #expect(UsageParser.resolveReset(day: "Feb 29", time: "9:00am", zoneID: "America/Los_Angeles", now: now) == nil)
    }

    @Test func resetOutsideWindowIsRejected() {
        #expect(UsageParser.resolveReset(day: "Jun 1", time: "9:00am", zoneID: "America/Los_Angeles", now: fixtureNow) == nil)
    }

    // 3. Lowercase am/pm with or without a space; 12am is midnight.
    @Test(arguments: ["12:19am", "12:19 am"])
    func lowercaseMeridiem(time: String) {
        #expect(UsageParser.resolveReset(day: "Dec 4", time: time, zoneID: "America/Los_Angeles", now: fixtureNow)
                == iso("2026-12-04T08:19:00Z"))
    }

    @Test func parsingIgnoresNonEnglishLocale() {
        // A formatter on a non-English locale can't read "Dec"/"AM"; the parser pins en_US_POSIX instead.
        let french = DateFormatter()
        french.locale = Locale(identifier: "fr_FR")
        french.timeZone = TimeZone(identifier: "America/Los_Angeles")
        french.dateFormat = "MMM d yyyy h:mma"
        #expect(french.date(from: "Dec 7 2026 10:59AM") == nil)
        #expect(UsageParser.resolveReset(day: "Dec 7", time: "10:59am", zoneID: "America/Los_Angeles", now: fixtureNow)
                == iso("2026-12-07T18:59:00Z"))
    }

    // 4. Model name comes from the text.
    @Test func modelNameIsReadFromText() {
        let text = "Current week (Opus 5.5): 41.5% used · resets Dec 7 at 10:59am (America/Los_Angeles)"
        let windows = UsageParser.windows(in: text, now: fixtureNow)
        #expect(windows.map(\.kind) == [.weekModel])
        #expect(windows.first?.modelName == "Opus 5.5")
        #expect(windows.first?.usedPercent == 41.5)
    }

    // 5. Fail soft: keep what parses, never invent a 0%.
    @Test func malformedLineIsSkipped() {
        let text = fixture.replacingOccurrences(of: "Current week (all models): 13% used", with: "Current week (all models): ??% used")
        let windows = UsageParser.windows(in: text, now: fixtureNow)
        #expect(windows.map(\.kind) == [.session5h, .weekModel])
    }

    @Test func noPerModelCapGivesTwoWindows() {
        let text = fixture.replacingOccurrences(of: "Current week (Fable)", with: "Something else (Fable)")
        #expect(UsageParser.windows(in: text, now: fixtureNow).map(\.kind) == [.session5h, .weekAll])
    }

    @Test func garbageGivesNoWindows() {
        #expect(UsageParser.windows(in: "", now: fixtureNow).isEmpty)
        #expect(UsageParser.windows(in: "Current session: 5% used · resets Dec 4 at 12:19am (Not/AZone)", now: fixtureNow).isEmpty)
    }
}

@Suite struct SnapshotCodecTests {
    @Test func roundTripsAndCarriesNoEnvelope() throws {
        let snapshot = try UsageParser.snapshot(fromEnvelope: envelope(), now: fixtureNow)
        let data = try SnapshotCodec.encode(snapshot)
        #expect(try SnapshotCodec.decode(data) == snapshot)
        let keys = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(Set(keys) == ["windows", "capturedAt", "credentialExpiresAt"])
    }
}

@Suite struct BinaryResolutionTests {
    let home = URL(fileURLWithPath: "/Users/test")

    @Test func picksFirstCandidateInOrder() {
        let present: Set = ["/Users/test/.bun/bin/claude", "/usr/local/bin/claude"]
        let url = ClaudeCLI.resolveBinary(home: home, isExecutable: present.contains, shellLookup: { nil })
        #expect(url?.path == "/usr/local/bin/claude")
    }

    @Test func fallsBackToLoginShell() {
        let nvm = "/Users/test/.nvm/versions/node/v26/bin/claude"
        let url = ClaudeCLI.resolveBinary(home: home, isExecutable: { $0 == nvm }, shellLookup: { nvm })
        #expect(url?.path == nvm)
    }

    @Test func rejectsNonPathShellOutput() {
        // e.g. an alias: `command -v` prints "alias claude=..."
        #expect(ClaudeCLI.resolveBinary(home: home, isExecutable: { _ in false }, shellLookup: { "alias claude=x" }) == nil)
    }
}

@Suite struct ReviewFixTests {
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

    @Test func percentRoundsOnceAndRollsOverAtReset() {
        let window = UsageWindow(kind: .session5h, modelName: nil, usedPercent: 49.6, resetsAt: iso("2026-12-04T08:19:00Z"))
        #expect(window.percent(at: iso("2026-12-04T08:18:59Z")) == 50)
        #expect(window.percent(at: iso("2026-12-04T08:19:00Z")) == 0)
    }

    @Test func staleExactlyAtFifteenMinutes() {
        let snapshot = UsageSnapshot(windows: [], capturedAt: fixtureNow, credentialExpiresAt: nil)
        #expect(!snapshot.isStale(at: fixtureNow.addingTimeInterval(899)))
        #expect(snapshot.isStale(at: fixtureNow.addingTimeInterval(UsageSnapshot.staleAfter)))
    }
}

@Suite struct ProcessRunnerTests {
    @Test func drainsLargeOutputWithoutDeadlock() throws {
        let result = try ClaudeCLI.run(URL(fileURLWithPath: "/bin/sh"), ["-c", "head -c 200000 /dev/zero; head -c 100000 /dev/zero >&2"], timeout: 10)
        #expect(result.status == 0)
        #expect(result.stdout.count == 200_000)
        #expect(result.stderr.count == 100_000)
    }

    @Test func timesOutAndKillsChildThatIgnoresSIGTERM() {
        let start = Date.now
        #expect(throws: ClaudeCLIError.self) {
            try ClaudeCLI.run(URL(fileURLWithPath: "/bin/sh"), ["-c", "trap '' TERM; while :; do sleep 1; done"], timeout: 0.5)
        }
        #expect(Date.now.timeIntervalSince(start) < 5)
    }

    @Test func childPathIncludesBinaryDirectory() throws {
        let result = try ClaudeCLI.run(URL(fileURLWithPath: "/usr/bin/env"), [], timeout: 5)
        let path = String(decoding: result.stdout, as: UTF8.self).split(separator: "\n").first { $0.hasPrefix("PATH=") }
        #expect(path?.hasPrefix("PATH=/usr/bin:/opt/homebrew/bin:/usr/local/bin:") == true)
    }
}

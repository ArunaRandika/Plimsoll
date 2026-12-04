import Foundation
import Testing
import PlimsollDomain
@testable import PlimsollCLI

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

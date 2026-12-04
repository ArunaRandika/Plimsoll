import Foundation
import PlimsollCLI
import PlimsollStorage

// Terminal check: fetch once and print what the app and widget would show.
do {
    let snapshot = try await ClaudeUsageFetcher().fetchSnapshot()
    for window in snapshot.windows {
        let label = switch window.kind {
        case .session5h: "Session (5h)"
        case .weekAll: "Week (all models)"
        case .weekModel: "Week (\(window.modelName ?? "?"))"
        }
        let resets = window.resetsAt.formatted(date: .abbreviated, time: .shortened)
        print("\(label): \(window.usedPercent)% · resets \(resets) \(TimeZone.current.identifier)")
    }
    if snapshot.windows.count < 3 { print("(\(3 - snapshot.windows.count) window(s) unknown)") }
    if let expiry = snapshot.credentialExpiresAt {
        print("Credential expires: \(expiry.formatted())\(snapshot.credentialExpiresSoon() ? "  ⚠️ under 7 days" : "")")
    }
    print("\nsnapshot.json:\n" + String(decoding: try SnapshotFileStore.encode(snapshot), as: UTF8.self))
} catch {
    FileHandle.standardError.write(Data("probe failed: \(error)\n".utf8))
    exit(1)
}

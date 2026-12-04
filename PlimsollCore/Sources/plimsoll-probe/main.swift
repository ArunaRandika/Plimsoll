import Foundation
import PlimsollCore

guard let binary = ClaudeCLI.resolveBinary() else {
    FileHandle.standardError.write(Data("claude not found\n".utf8))
    exit(1)
}
print("claude: \(binary.path)")

do {
    let snapshot = try ClaudeCLI.fetchSnapshot(binary: binary)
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
    print("\nsnapshot.json:\n" + String(decoding: try SnapshotCodec.encode(snapshot), as: UTF8.self))
} catch {
    FileHandle.standardError.write(Data("probe failed: \(error)\n".utf8))
    exit(1)
}

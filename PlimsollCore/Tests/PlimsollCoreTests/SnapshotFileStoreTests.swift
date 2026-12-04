import Foundation
import Testing
import PlimsollCLI
import PlimsollDomain
import PlimsollStorage

@Suite struct SnapshotFileStoreTests {
    @Test func savesIntoMissingDirectoryAndLoadsBack() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SnapshotFileStore(fileURL: dir.appending(path: "widget/snapshot.json"))
        #expect(store.load() == nil)
        let snapshot = UsageSnapshot.sample(at: fixtureNow)
        try store.save(snapshot)   // creates the missing directory
        #expect(store.load() == snapshot)
    }

    // The sandbox case (container vs real home) can't be exercised from an unsandboxed test; this pins the path.
    @Test func defaultFileMatchesTheWidgetEntitlement() {
        #expect(SnapshotFileStore.defaultFile.path.hasSuffix("/Library/Application Support/Plimsoll/widget/snapshot.json"))
        #expect(!SnapshotFileStore.defaultFile.path.contains("/Library/Containers/"))
    }

    @Test func roundTripsAndCarriesNoEnvelope() throws {
        let snapshot = try UsageParser.snapshot(fromEnvelope: envelope(), now: fixtureNow)
        let data = try SnapshotFileStore.encode(snapshot)
        #expect(try SnapshotFileStore.decode(data) == snapshot)
        let keys = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys
        #expect(Set(keys) == ["windows", "capturedAt", "credentialExpiresAt"])
    }
}

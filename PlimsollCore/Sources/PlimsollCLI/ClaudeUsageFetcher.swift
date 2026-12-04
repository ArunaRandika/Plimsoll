import Foundation
import PlimsollDomain

public enum ClaudeCLIError: Error {
    case notFound
    case timedOut
    case failed(status: Int32, stderr: String)
}

/// Fetches usage by running `claude -p "/usage" --output-format json` (a local command: no tokens, no cost).
public actor ClaudeUsageFetcher: UsageFetching {
    private let timeout: TimeInterval
    private var binary: URL?

    public init(timeout: TimeInterval = 15) {
        self.timeout = timeout
    }

    public func fetchSnapshot() async throws -> UsageSnapshot {
        let binary = try await resolvedBinary()
        let timeout = timeout
        do {
            let output = try await ProcessRunner.runOffThread {
                try ProcessRunner.run(binary, ["-p", "/usage", "--output-format", "json"], timeout: timeout)
            }
            guard output.status == 0 else {
                throw ClaudeCLIError.failed(status: output.status, stderr: String(decoding: output.stderr, as: UTF8.self))
            }
            return try UsageParser.snapshot(fromEnvelope: output.stdout, now: .now)
        } catch {
            self.binary = nil   // re-resolve next time in case claude moved
            throw error
        }
    }

    /// Resolved once and cached; the login-shell fallback is slow.
    private func resolvedBinary() async throws -> URL {
        if let binary { return binary }
        guard let found = try await ProcessRunner.runOffThread({ ClaudeBinaryLocator.locate() }) else {
            throw ClaudeCLIError.notFound
        }
        binary = found
        return found
    }
}

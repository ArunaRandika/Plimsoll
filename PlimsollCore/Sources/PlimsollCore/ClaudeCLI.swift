import Foundation

public enum ClaudeCLIError: Error {
    case notFound
    case timedOut
    case failed(status: Int32, stderr: String)
}

public enum ClaudeCLI {
    /// GUI apps don't inherit the shell PATH, so look in known install locations first.
    public static func candidatePaths(home: URL = PlimsollPaths.realHome) -> [String] {
        ["/opt/homebrew/bin/claude",
         "/usr/local/bin/claude",
         home.appendingPathComponent(".local/bin/claude").path,
         home.appendingPathComponent(".claude/local/claude").path,
         home.appendingPathComponent(".bun/bin/claude").path]
    }

    public static func resolveBinary(
        home: URL = PlimsollPaths.realHome,
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) },
        shellLookup: () -> String? = loginShellLookup
    ) -> URL? {
        if let path = candidatePaths(home: home).first(where: isExecutable) {
            return URL(fileURLWithPath: path)
        }
        guard let path = shellLookup(), path.hasPrefix("/"), isExecutable(path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    public static func loginShellLookup() -> String? {
        guard let result = try? run(URL(fileURLWithPath: "/bin/zsh"), ["-lc", "command -v claude"], timeout: 15),
              result.status == 0 else { return nil }
        return String(decoding: result.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Runs `claude -p "/usage" --output-format json` and parses it. Blocking; call off the main thread.
    public static func fetchSnapshot(binary: URL, timeout: TimeInterval = 15, now: () -> Date = { .now }) throws -> UsageSnapshot {
        let result = try run(binary, ["-p", "/usage", "--output-format", "json"], timeout: timeout)
        guard result.status == 0 else {
            throw ClaudeCLIError.failed(status: result.status, stderr: String(decoding: result.stderr, as: UTF8.self))
        }
        return try UsageParser.snapshot(fromEnvelope: result.stdout, now: now())
    }

    struct ProcessResult {
        let status: Int32
        let stdout: Data
        let stderr: Data
    }

    static func run(_ executable: URL, _ arguments: [String], timeout: TimeInterval) throws -> ProcessResult {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = PlimsollPaths.realHome
        process.standardInput = FileHandle.nullDevice
        // GUI apps get launchd's bare PATH; script installs (`#!/usr/bin/env node`) need node next to the binary.
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = [executable.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin",
                               environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"].joined(separator: ":")
        process.environment = environment
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        try process.run()

        // Drain both pipes concurrently so a full pipe buffer can't deadlock the child.
        let outData = PipeDrain(out), errData = PipeDrain(err)
        guard exited.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            if exited.wait(timeout: .now() + 2) == .timedOut { kill(process.processIdentifier, SIGKILL) }
            throw ClaudeCLIError.timedOut
        }
        return ProcessResult(status: process.terminationStatus, stdout: outData.wait(), stderr: errData.wait())
    }
}

/// Reads a pipe to EOF on a background queue.
private final class PipeDrain: @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    private let done = DispatchSemaphore(value: 0)

    init(_ pipe: Pipe) {
        DispatchQueue.global().async {
            let read = pipe.fileHandleForReading.readDataToEndOfFile()
            self.lock.withLock { self.data = read }
            self.done.signal()
        }
    }

    func wait() -> Data {
        // A grandchild holding the pipe open shouldn't hang us after the child exited; give up with no output.
        _ = done.wait(timeout: .now() + 2)
        return lock.withLock { data } ?? Data()
    }
}

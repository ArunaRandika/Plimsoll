import Foundation
import PlimsollStorage

public struct ProcessOutput: Sendable {
    public let status: Int32
    public let stdout: Data
    public let stderr: Data
}

public enum ProcessRunner {
    /// Runs a process to completion with a timeout. Blocking; use `runOffThread` from async code.
    public static func run(_ executable: URL, _ arguments: [String], timeout: TimeInterval) throws -> ProcessOutput {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = UserHome.url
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
        return ProcessOutput(status: process.terminationStatus, stdout: outData.wait(), stderr: errData.wait())
    }

    /// Runs blocking work on a GCD thread so it doesn't tie up Swift's cooperative thread pool.
    static func runOffThread<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async { continuation.resume(with: Result { try work() }) }
        }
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

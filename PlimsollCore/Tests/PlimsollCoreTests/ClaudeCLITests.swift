import Foundation
import Testing
import PlimsollCLI

@Suite struct BinaryResolutionTests {
    let home = URL(fileURLWithPath: "/Users/test")

    @Test func picksFirstCandidateInOrder() {
        let present: Set = ["/Users/test/.bun/bin/claude", "/usr/local/bin/claude"]
        let url = ClaudeBinaryLocator.locate(home: home, isExecutable: present.contains, shellLookup: { nil })
        #expect(url?.path == "/usr/local/bin/claude")
    }

    @Test func fallsBackToLoginShell() {
        let nvm = "/Users/test/.nvm/versions/node/v26/bin/claude"
        let url = ClaudeBinaryLocator.locate(home: home, isExecutable: { $0 == nvm }, shellLookup: { nvm })
        #expect(url?.path == nvm)
    }

    @Test func rejectsNonPathShellOutput() {
        // e.g. an alias: `command -v` prints "alias claude=..."
        #expect(ClaudeBinaryLocator.locate(home: home, isExecutable: { _ in false }, shellLookup: { "alias claude=x" }) == nil)
    }
}

@Suite struct ProcessRunnerTests {
    @Test func drainsLargeOutputWithoutDeadlock() throws {
        let result = try ProcessRunner.run(URL(fileURLWithPath: "/bin/sh"), ["-c", "head -c 200000 /dev/zero; head -c 100000 /dev/zero >&2"], timeout: 10)
        #expect(result.status == 0)
        #expect(result.stdout.count == 200_000)
        #expect(result.stderr.count == 100_000)
    }

    @Test func timesOutAndKillsChildThatIgnoresSIGTERM() {
        let start = Date.now
        #expect(throws: ClaudeCLIError.self) {
            try ProcessRunner.run(URL(fileURLWithPath: "/bin/sh"), ["-c", "trap '' TERM; while :; do sleep 1; done"], timeout: 0.5)
        }
        #expect(Date.now.timeIntervalSince(start) < 5)
    }

    @Test func childPathIncludesBinaryDirectory() throws {
        let result = try ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/env"), [], timeout: 5)
        let path = String(decoding: result.stdout, as: UTF8.self).split(separator: "\n").first { $0.hasPrefix("PATH=") }
        #expect(path?.hasPrefix("PATH=/usr/bin:/opt/homebrew/bin:/usr/local/bin:") == true)
    }
}

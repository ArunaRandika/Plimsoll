import Foundation
import PlimsollStorage

public enum ClaudeBinaryLocator {
    /// GUI apps don't inherit the shell PATH, so look in known install locations first.
    public static func candidatePaths(home: URL = UserHome.url) -> [String] {
        ["/opt/homebrew/bin/claude",
         "/usr/local/bin/claude",
         home.appending(path: ".local/bin/claude").path,
         home.appending(path: ".claude/local/claude").path,
         home.appending(path: ".bun/bin/claude").path]
    }

    /// Blocking: the login-shell fallback can take a moment.
    public static func locate(
        home: URL = UserHome.url,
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
        guard let output = try? ProcessRunner.run(URL(fileURLWithPath: "/bin/zsh"), ["-lc", "command -v claude"], timeout: 15),
              output.status == 0 else { return nil }
        return String(decoding: output.stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

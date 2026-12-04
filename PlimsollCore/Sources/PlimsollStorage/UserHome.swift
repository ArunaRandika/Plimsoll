import Foundation

public enum UserHome {
    /// The user's real home. Inside a sandboxed extension `NSHomeDirectory()` is the container, so ask passwd.
    public static var url: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }
}

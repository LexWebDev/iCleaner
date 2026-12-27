import Foundation

struct FileIdentity: Sendable, Equatable {
    let device: dev_t
    let fileNumber: UInt64
    let owner: uid_t

    init?(of url: URL) {
        var information = stat()
        guard lstat(url.path(percentEncoded: false).withoutTrailingSlash, &information) == 0 else { return nil }

        device = information.st_dev
        fileNumber = information.st_ino
        owner = information.st_uid
    }

    static func realFolder(of url: URL) -> String? {
        let folder = url.deletingLastPathComponent().path(percentEncoded: false)
        guard let resolved = realpath(folder, nil) else { return nil }
        defer { free(resolved) }

        return String(cString: resolved)
    }
}

extension String {
    /// `lstat` and AppleScript treat `link/` as the folder behind the link.
    var withoutTrailingSlash: String {
        count > 1 && hasSuffix("/") ? String(dropLast()) : self
    }
}

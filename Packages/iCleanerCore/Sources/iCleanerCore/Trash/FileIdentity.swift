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

    /// The same as `realFolder`, also when some of the last folders do not exist yet.
    static func expectedFolder(of url: URL) -> String? {
        if let folder = realFolder(of: url) { return folder }
        let parent = url.deletingLastPathComponent()
        guard parent.pathComponents.count > 1 else { return nil }

        return expectedFolder(of: parent).map { ($0 == "/" ? "" : $0) + "/" + parent.lastPathComponent }
    }
}

extension String {
    /// `lstat` and AppleScript treat `link/` as the folder behind the link.
    var withoutTrailingSlash: String {
        count > 1 && hasSuffix("/") ? String(dropLast()) : self
    }
}

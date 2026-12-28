import Foundation

enum FolderInspector {
    enum Presence: Equatable {
        case missing
        case present(fileNumber: UInt64)
        case unknown
    }

    private static let containerMetadataName = ".com.apple.containermanagerd.metadata.plist"

    static func key(for item: URL, in kind: LocationKind) -> ItemKey {
        let fileName = item.lastPathComponent
        guard kind == .containers, UUID(uuidString: fileName) != nil, let identifier = containerIdentifier(of: item)
        else {
            return ItemKey(fileName: fileName)
        }

        return ItemKey(fileName: identifier)
    }

    static func containerIdentifier(of container: URL) -> String? {
        guard let data = try? Data(contentsOf: container.appending(path: containerMetadataName)),
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil)
        else { return nil }

        return (plist as? [String: Any])?["MCMMetadataIdentifier"] as? String
    }

    static func presence(of url: URL) -> Presence {
        var information = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            path.map { lstat($0, &information) } ?? -1
        }

        if result == 0 {
            return .present(fileNumber: information.st_ino)
        }

        return errno == ENOENT || errno == ENOTDIR ? .missing : .unknown
    }

    static func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }

    static func leadsThroughLink(_ url: URL, below root: URL) -> Bool {
        let rootPath = root.path(percentEncoded: false).withoutTrailingSlash
        var folder = url.path(percentEncoded: false).withoutTrailingSlash

        while folder.hasPrefix(rootPath + "/") {
            folder = (folder as NSString).deletingLastPathComponent
            if isSymbolicLink(URL(filePath: folder)) { return true }
        }

        return false
    }

    static func mayContainDocuments(_ item: URL, in kind: LocationKind) -> Bool {
        switch kind {
        case .containers: hasDocuments(in: item.appending(path: "Data/Documents"))
        case .groupContainers: hasDocuments(in: item.appending(path: "Documents"))
        default: false
        }
    }

    private static func hasDocuments(in folder: URL) -> Bool {
        guard presence(of: folder) != .missing else { return false }
        guard !isSymbolicLink(folder) else { return false }
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        else { return true }

        return items.contains { $0 != ".DS_Store" }
    }
}

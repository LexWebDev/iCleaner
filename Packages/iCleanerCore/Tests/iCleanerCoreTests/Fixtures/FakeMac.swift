import Foundation

@testable import iCleanerCore

final class FakeMac: Sendable {
    let root: URL
    var applications: URL { root.appending(path: "Applications") }
    var home: URL { root.appending(path: "home") }
    var homeLibrary: URL { home.appending(path: "Library") }
    var localLibrary: URL { root.appending(path: "Library") }

    init() throws {
        let temporaryFolder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        root = temporaryFolder.appending(path: "FakeMac-\(UUID().uuidString)")

        for folder in ["Applications", "home/Library", "Library"] {
            try addFolder(folder)
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    func exists(_ url: URL) -> Bool {
        FolderInspector.presence(of: url) != .missing
    }

    func relativePath(of url: URL) -> String {
        let prefix = root.resolvingSymlinksInPath().path + "/"
        let parent = url.deletingLastPathComponent().resolvingSymlinksInPath()
        let path = parent.appending(path: url.lastPathComponent).path

        return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
    }

    @discardableResult
    func addFolder(_ path: String) throws -> URL {
        let folder = root.appending(path: path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        return folder
    }

    @discardableResult
    func addFile(_ path: String, contents: Data = Data("data".utf8)) throws -> URL {
        let file = root.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: file)

        return file
    }

    @discardableResult
    func addApp(
        _ name: String,
        id: String,
        bundleName: String? = nil,
        version: String? = "1.0",
        nested: [String: String] = [:],
        at folder: String = "Applications"
    ) throws -> URL {
        let appPath = "\(folder)/\(name).app"
        var info = ["CFBundleIdentifier": id]
        info["CFBundleName"] = bundleName
        info["CFBundleShortVersionString"] = version
        try addInfoPlist(info, to: appPath)

        for (nestedPath, nestedIdentifier) in nested {
            try addInfoPlist(["CFBundleIdentifier": nestedIdentifier], to: "\(appPath)/Contents/\(nestedPath)")
        }

        return root.appending(path: appPath)
    }

    private func addInfoPlist(_ info: [String: String], to bundlePath: String) throws {
        let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try addFile("\(bundlePath)/Contents/Info.plist", contents: plist)
    }
}

struct FakeSignatures: SignatureReading {
    var byAppName: [String: CodeSignature] = [:]

    func signature(of bundleURL: URL) -> CodeSignature? {
        byAppName[bundleURL.deletingPathExtension().lastPathComponent]
    }
}

struct FakeAppFinder: AppFinding {
    var urls: [URL] = []

    func appURLs() async -> [URL] { urls }
}

extension Result {
    var isSuccess: Bool { failure == nil }

    var failure: Failure? {
        if case .failure(let error) = self { error } else { nil }
    }
}

extension Dictionary {
    func allSucceed<Success, Failure>() -> Bool where Value == Result<Success, Failure> {
        !isEmpty && values.allSatisfy(\.isSuccess)
    }
}

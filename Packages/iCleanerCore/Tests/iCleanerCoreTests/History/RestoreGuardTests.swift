import Foundation
import Testing

@testable import iCleanerCore

struct RestoreGuardTests {
    private let scene: HistoryScene

    init() throws {
        scene = try HistoryScene()
    }

    private func allows(_ original: String, from trashed: String = "Trash/x") -> Bool {
        let root = scene.mac.root.path
        let item = MovedItem(
            original: URL(filePath: "\(root)/\(original)"), trashed: URL(filePath: "\(root)/\(trashed)"))

        return scene.restoreGuard.allows(item)
    }

    @Test(arguments: [
        "Applications/Zed.app",
        "home/Applications/Chrome Apps.localized/Docs.app",
        "home/Library/Caches/dev.zed.Zed",
        "home/Library/Containers/dev.zed.Zed/Data/Library/Caches/images",
        "home/Library/Application Support/Google/Chrome",
        "home/Library/Application Support/Caches/zed-updater",
        "home/.zed",
        "home/.config/zed",
        "Library/Application Support/Zed",
        "home/Library/LaunchAgents/dev.zed.Zed.plist",
    ])
    func allowsPlacesFilesAreTakenFrom(path: String) {
        #expect(allows(path))
    }

    @Test(arguments: [
        "home/Documents/x",
        "home/.ssh",
        "home/.config",
        "home/Library/Mail/x",
        "home/Library/Caches",
        "home/Library/Application Support/CrashReporter",
        "home/Library/Application Support/AddressBook/x",
        "home/Library/Application Support/Caches/x",
        "home/Library/Application Support/Caches/zed-updater/x",
        "home/Library/Preferences/com.apple.finder.plist",
        "home/Library/Caches/com.apple.dt.Xcode",
        "home/Library/Application Support/crashreporter",
        "home/Library/Caches/../Mail/x",
        "Applications/tool",
        "Applications/A/B/C.app",
        "Applications/Zed.app/Contents/x.app",
        "Library/Frameworks/x",
        "Library/LaunchDaemons/dev.zed.Zed.plist",
        "Library/LaunchAgents/dev.zed.Zed.plist",
        "Library/PrivilegedHelperTools/dev.zed.Zed",
    ])
    func refusesOtherPlaces(path: String) {
        #expect(!allows(path))
    }

    @Test func containerNamedByUUIDIsKnownByItsMetadata() throws {
        let names = ["2FD6ACC5-1DB7-57F3-BC27-79AED949D5EC", "3FD6ACC5-1DB7-57F3-BC27-79AED949D5EC"]
        for (name, identifier) in zip(names, ["dev.zed.Zed", "com.apple.Safari"]) {
            let metadata = try PropertyListSerialization.data(
                fromPropertyList: ["MCMMetadataIdentifier": identifier], format: .binary, options: 0)
            let file = ".com.apple.containermanagerd.metadata.plist"
            try scene.mac.addFile("home/Library/Containers/\(name)/\(file)", contents: metadata)
            try scene.mac.addFile("Trash/\(name)/\(file)", contents: metadata)
        }
        let unknown = "home/Library/Containers/4FD6ACC5-1DB7-57F3-BC27-79AED949D5EC"

        #expect(allows("home/Library/Containers/\(names[0])/Data/Library/Caches/x"))
        #expect(!allows("home/Library/Containers/\(names[1])/Data/Library/Caches/x"))
        #expect(!allows("\(unknown)/Data/Library/Caches/x"))

        try FileManager.default.removeItem(at: scene.mac.homeLibrary.appending(path: "Containers"))
        #expect(allows("home/Library/Containers/\(names[0])", from: "Trash/\(names[0])"))
        #expect(!allows("home/Library/Containers/\(names[1])", from: "Trash/\(names[1])"))
    }

    @Test func takesFilesOnlyFromTheTrashAndTheHoldingFolder() throws {
        try scene.mac.addFolder("Removed/1")
        try scene.mac.addFolder("Trash/folder")

        #expect(allows("home/.zed", from: "Removed/1/x"))
        #expect(!allows("home/.zed", from: "Removed/x"))
        #expect(!allows("home/.zed", from: "Trash/folder/x"))
        #expect(!allows("home/.zed", from: "home/Documents/x"))
        #expect(!allows("home/.zed", from: "Trash/../home/x"))
    }

    @Test func refusesALinkOnTheWayBack() throws {
        let documents = try scene.mac.addFolder("home/Documents")
        let link = scene.mac.homeLibrary.appending(path: "Caches/Google")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: documents)

        #expect(!allows("home/Library/Caches/Google/Chrome"))
    }
}

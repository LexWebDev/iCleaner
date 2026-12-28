import Foundation
import Testing

@testable import iCleanerCore

struct OrphanFinderTests {
    private let mac: FakeMac
    private let figma: AppIdentity

    init() throws {
        mac = try FakeMac()
        figma = AppIdentity(
            bundleURL: try mac.addApp("Figma", id: "com.figma.Desktop"), bundleIdentifier: "com.figma.Desktop",
            names: ["Figma"])
    }

    private func find(known: Set<String> = []) async -> OrphanSearch {
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let finder = OrphanFinder(
            locations: locations, registry: FakeRegistry(known: known), signatures: FakeSignatures())

        return await finder.find(installed: InstalledApps(listed: [figma], all: [figma]))
    }

    private func addEngineFolder(_ path: String) throws {
        try mac.addFolder("\(path)/GPUCache")
        try mac.addFolder("\(path)/Local Storage")
    }

    @Test func gathersFilesOfOneAppTogether() async throws {
        try mac.addFile("home/Library/Preferences/com.spotify.client.plist")
        try mac.addFolder("home/Library/Caches/com.spotify.client.helper")
        try mac.addFolder("home/Library/Caches/com.figma.Desktop")

        let groups = await find().groups

        #expect(groups.map(\.name) == ["Spotify"])
        #expect(groups.first?.files.count == 2)
        #expect(groups.first?.certainty == .certain)
        #expect(groups.first?.modified != nil)
        #expect(Set(groups.flatMap(\.files).map(\.category)) == [.data, .cache])
    }

    @Test func findsFoldersOfAppsBuiltOnABrowserEngine() async throws {
        try addEngineFolder("home/Library/Application Support/Trae")
        try addEngineFolder("home/Library/Application Support/figma-desktop")
        try addEngineFolder("home/Library/Application Support/com.figma.Desktop")
        try addEngineFolder("home/Library/Application Support/com.microsoft.EdgeWebView")
        try addEngineFolder("home/Library/Logs/Other")
        try mac.addFolder("home/Library/Application Support/mkcert")
        try mac.addFolder("home/Library/Application Support/Half/GPUCache")

        let groups = await find().groups

        #expect(groups.map(\.name) == ["Trae"])
        #expect(groups.first?.certainty == .possible)
        #expect(groups.first?.files.map(\.reason) == [.engineFolder])
    }

    @Test func updaterFolderJoinsTheDataOfItsApp() async throws {
        try addEngineFolder("home/Library/Application Support/Cursor")
        try mac.addFolder("home/Library/Application Support/Caches/cursor-updater")
        try mac.addFolder("home/Library/Caches/antigravity-updater")
        try mac.addFolder("home/Library/Caches/figma-updater")

        let groups = await find().groups

        #expect(groups.map(\.name) == ["Antigravity", "Cursor"])
        #expect(groups.map(\.files.count) == [1, 2])
        #expect(groups.allSatisfy { $0.certainty == .possible })
    }

    @Test(arguments: ["com.spotify.client", "com.spotify.client.helper"])
    func appKnownToTheSystemIsNotRemoved(identifier: String) async throws {
        try mac.addFile("home/Library/Preferences/com.spotify.client.plist")
        try mac.addFolder("home/Library/Caches/com.spotify.client.helper")

        #expect(await find(known: [identifier]).groups.isEmpty)
    }

    @Test(arguments: ["LaunchDaemons", "LaunchAgents", "PrivilegedHelperTools"])
    func systemServiceProtectsItsApp(folder: String) async throws {
        try mac.addFile("home/Library/Preferences/com.vpn.tunnel.plist")
        try mac.addFile("Library/\(folder)/com.vpn.tunnel.daemon")

        #expect(await find().groups.isEmpty)
    }

    @Test func sharedLibraryIsNotSearched() async throws {
        try mac.addFolder("Library/Application Support/com.spotify.client")
        try mac.addFile("Library/Preferences/com.spotify.client.plist")

        #expect(await find().groups.isEmpty)
    }

    @Test func workingAgentProtectsItsApp() async throws {
        let program = try mac.addFile("tools/agent")
        try addAgent(program: program.path)
        try mac.addFile("home/Library/Preferences/com.sync.tool.plist")
        #expect(await find().groups.isEmpty)

        try FileManager.default.removeItem(at: program)
        #expect(await find().groups.map(\.files.count) == [2])
    }

    @Test func unreadableAgentProtectsItsApp() async throws {
        try mac.addFile("home/Library/LaunchAgents/com.sync.tool.plist")

        #expect(await find().groups.isEmpty)
    }

    @Test func linksAreLeftAlone() async throws {
        let target = try mac.addFolder("elsewhere")
        try mac.addFolder("home/Library/Caches")
        try FileManager.default.createSymbolicLink(
            at: mac.homeLibrary.appending(path: "Caches/com.spotify.client"), withDestinationURL: target)

        #expect(await find().groups.isEmpty)
    }

    @Test func containerWithDocumentsIsMarked() async throws {
        try mac.addFile("home/Library/Containers/com.notes.writer/Data/Documents/book.txt")

        #expect(await find().groups.first?.files.first?.mayContainDocuments == true)
    }

    @Test func unreadableFolderIsReported() async throws {
        let folder = try mac.addFolder("home/Library/Caches")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

        #expect(await find().unreadable.map(\.lastPathComponent) == ["Caches"])
    }

    private func addAgent(program: String) throws {
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["Label": "com.sync.tool", "ProgramArguments": [program, "--run"]], format: .xml,
            options: 0)
        try mac.addFile("home/Library/LaunchAgents/com.sync.tool.plist", contents: plist)
    }
}

struct FakeRegistry: AppRegistry {
    let known: Set<String>
    var installed: [URL] = []

    func knows(_ identifier: String) async -> Bool { known.contains(identifier) }
    func programs() async -> [URL] { installed }
}

import Foundation
import Testing

@testable import iCleanerCore

/// Programs that are still here, but not where or how iCleaner lists apps.
struct LivingProgramsTests {
    private let mac: FakeMac
    private var locations: SearchLocations { SearchLocations(home: mac.home, localLibrary: mac.localLibrary) }

    init() throws {
        mac = try FakeMac()
    }

    private func find(
        installed: [AppIdentity] = [], programs: [URL] = [], known: Set<String> = [],
        groups: [String: Set<String>] = [:]
    ) async -> [OrphanGroup] {
        let signatures = FakeSignatures(
            byAppName: groups.mapValues { CodeSignature(teamIdentifier: nil, applicationGroups: $0) })
        let finder = OrphanFinder(
            locations: locations, registry: FakeRegistry(known: known, installed: programs), signatures: signatures)

        return await finder.find(installed: InstalledApps(listed: installed, all: installed)).groups
    }

    private func addEngineFolder(_ path: String) throws {
        try mac.addFolder("\(path)/GPUCache")
        try mac.addFolder("\(path)/Local Storage")
    }

    @Test func shortIdentifierOwnsItsFiles() async throws {
        try mac.addFolder("home/Library/Caches/md.obsidian.ShipIt")
        let bundle = try mac.addApp("Obsidian", id: "md.obsidian")
        let obsidian = AppIdentity(bundleURL: bundle, bundleIdentifier: "md.obsidian", names: ["Obsidian"])

        #expect(await find(installed: [obsidian]).isEmpty)
        #expect(await find(known: ["md.obsidian"]).isEmpty)
        #expect(await find().count == 1)
    }

    @Test func appOnAnotherDiskKeepsEverything() async throws {
        try mac.addFolder("home/Library/Group Containers/group.com.maker.editor.shared")
        try mac.addFile("home/Library/Preferences/com.maker.Editor.mac.plist")
        try mac.addFolder("home/Library/Containers/com.maker.EditorWidget")
        try addEngineFolder("home/Library/Application Support/Editor Pro")
        let app = try mac.addApp(
            "Editor Pro", id: "com.maker.Editor", nested: ["PlugIns/Widget.appex": "com.maker.EditorWidget"],
            at: "Disk")

        #expect(await find().count == 3)
        #expect(await find(programs: [app]).isEmpty)
    }

    @Test func intermediateIdentifierIsAskedAbout() async throws {
        try mac.addFolder("home/Library/Caches/com.maker.editor.mac.ShipIt")

        #expect(await find(known: ["com.maker.editor.mac"]).isEmpty)
    }

    @Test func otherAppOfALivingCompanyIsDoubtful() async throws {
        try mac.addFile("home/Library/Preferences/com.maker.viewer.plist")
        let app = try mac.addApp("Editor", id: "com.maker.Editor", at: "Disk")

        #expect(await find().map(\.certainty) == [.certain])
        #expect(await find(programs: [app]).map(\.certainty) == [.possible])
    }

    @Test func brokenAndMobileAppsStillClaimTheirNames() async throws {
        try addEngineFolder("home/Library/Application Support/Broken")
        try addEngineFolder("home/Library/Application Support/Pad")
        try mac.addFile("home/Library/Preferences/com.pad.game.plist")
        let broken = try mac.addFolder("Disk/Broken.app")
        let mobile = try mac.addFolder("Disk/Pad.app")
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": "com.pad.game"], format: .binary, options: 0)
        try mac.addFile("Disk/Pad.app/Wrapper/Game.app/Info.plist", contents: plist)

        #expect(await find().count == 3)
        #expect(await find(programs: [broken, mobile]).isEmpty)
    }

    @Test(arguments: [
        "Library/Audio/Plug-Ins/VST3", "home/Library/Audio/Plug-Ins/Components", "Library/PreferencePanes",
        "home/Library/Input Methods", "Library/QuickLook", "home/Library/Screen Savers", "Library/Extensions",
        "home/Library/Services", "home/Library/Application Support/Maker",
        "home/Library/Application Support/Steam/steamapps/common/ProQ",
    ])
    func plugInOwnsItsFiles(folder: String) async throws {
        try mac.addFile("home/Library/Preferences/com.fabfilter.ProQ.plist")
        #expect(await find().map(\.name) == ["ProQ"])

        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": "com.fabfilter.ProQ"], format: .xml, options: 0)
        let isApp = folder.contains("Application Support")
        try mac.addFile("\(folder)/ProQ.\(isApp ? "app" : "vst3")/Contents/Info.plist", contents: plist)

        #expect(await find().isEmpty)
    }

    @Test func groupOfAnExtensionIsNotAnOrphan() async throws {
        try mac.addFolder("home/Library/Group Containers/group.net.other.storage")
        let app = try mac.addApp(
            "Host", id: "com.host.Main", nested: ["PlugIns/HostWidget.appex": "com.host.Main.Widget"])
        let groups: [String: Set<String>] = ["HostWidget": ["group.net.other.storage"]]
        let host = AppIdentity(bundleURL: app, bundleIdentifier: "com.host.Main", names: ["Host"])

        #expect(await find(installed: [host]).count == 1)
        #expect(await find(installed: [host], groups: groups).isEmpty)
    }

    @Test func livingAgentSpeaksForItsCompanyAndLabel() async throws {
        let program = try mac.addFile("tools/agent")
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["Label": "net.engine.core", "Program": program.path], format: .xml, options: 0)
        try mac.addFile("home/Library/LaunchAgents/com.sync.agent.plist", contents: plist)
        try mac.addFile("home/Library/Preferences/com.sync.tool.plist")
        try mac.addFolder("home/Library/Caches/net.engine.core")

        let groups = await find()

        #expect(groups.map(\.name) == ["Tool"])
        #expect(groups.map(\.certainty) == [.possible])
    }

    @Test func namesakeOfAnInstalledAppIsDoubtful() async throws {
        try mac.addFile("home/Library/Preferences/org.telegram.desktop.plist")
        let telegram = AppIdentity(
            bundleURL: try mac.addApp("Telegram", id: "ru.keepcoder.Telegram"),
            bundleIdentifier: "ru.keepcoder.Telegram", names: ["Telegram"])

        #expect(await find(installed: [telegram]).map(\.certainty) == [.possible])
    }

    @Test func fileNamedAfterAnAppIsNotAnOrphan() async throws {
        try mac.addFile("home/Library/Preferences/com.odd.name.plist")
        let odd = AppIdentity(
            bundleURL: URL(filePath: "/x/Odd.app"), bundleIdentifier: "odd", names: ["com.odd.name"])

        #expect(await find(installed: [odd]).isEmpty)
    }

    @Test func systemFoldersAreNotOrphans() async throws {
        try addEngineFolder("home/Library/Application Support/Knowledge")

        #expect(await find().isEmpty)
    }

    @Test func trashedAppIsNotAlive() async throws {
        try mac.addFile("home/Library/Preferences/com.maker.editor.plist")
        let app = try mac.addApp("Editor", id: "com.maker.editor", at: "home/.Trash")

        #expect(await find(programs: [app]).count == 1)
    }

    @Test @MainActor func runningAppIsFoundWhateverTheCase() {
        #expect(SystemAppRegistry.isSame("com.microsoft.VSCode", "com.microsoft.vscode"))
        #expect(!SystemAppRegistry.isSame(nil, "com.microsoft.vscode"))
    }
}

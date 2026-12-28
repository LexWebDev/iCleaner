import Foundation
import Testing

@testable import iCleanerCore

struct OrphanRulesTests {
    private static let installed = [
        AppIdentity(
            bundleURL: URL(filePath: "/Applications/ChatGPT.app"), bundleIdentifier: "com.openai.codex",
            names: ["ChatGPT"]),
        AppIdentity(
            bundleURL: URL(filePath: "/Applications/Figma.app"), bundleIdentifier: "com.figma.Desktop",
            names: ["Figma"], nestedIdentifiers: ["net.helper.figma.Agent"],
            applicationGroups: ["group.net.shared.figma"]),
        AppIdentity(
            bundleURL: URL(filePath: "/Applications/remove.bg.app"), bundleIdentifier: "bg.remove.mac.new",
            names: ["remove.bg"], updaterFolderName: "removebg-updater"),
    ]

    private let rules = OrphanRules(installed: InstalledApps(listed: installed, all: installed))

    private func trace(_ fileName: String) -> OrphanTrace? {
        rules.trace(of: ItemKey(fileName: fileName), fileName: fileName)
    }

    @Test(arguments: [
        ("com.insomnia.app", "com.insomnia", "Insomnia"),
        ("com.spotify.client", "com.spotify", "Spotify"),
        ("com.spotify.installer", "com.spotify", "Spotify"),
        ("com.pieces.os", "com.pieces", "Pieces"),
        ("group.eu.livesport.shared-cache", "eu.livesport", "Livesport"),
        ("com.macpaw.CleanMyMac4.Menu.binarycookies", "com.macpaw.cleanmymac4", "CleanMyMac4"),
        ("group.com.linguee.DeepL", "com.linguee.deepl", "DeepL"),
        ("VKST52VQVP.com.webcatalog.translatium", "com.webcatalog.translatium", "Translatium"),
        ("com.AlgoAlpha.Echo.savedState", "com.algoalpha.echo", "Echo"),
        ("pl.maketheweb.TopNotch", "pl.maketheweb.topnotch", "TopNotch"),
    ])
    func recognisesARemovedApp(fileName: String, identifier: String, name: String) throws {
        let trace = try #require(trace(fileName))

        #expect(trace.identifier == identifier)
        #expect(trace.name == name)
        #expect(trace.certainty == .certain)
    }

    @Test func anotherAppOfTheSameCompanyMakesItDoubtful() {
        #expect(trace("com.openai.atlas.web.plist")?.certainty == .possible)
    }

    @Test(arguments: [
        "com.openai.codex", "com.openai.codex.helper.plist", "com.figma.Desktop.ShipIt", "net.helper.figma.Agent",
        "group.net.shared.figma", "bg.remove.mac.new.ShipIt",
    ])
    func filesOfInstalledAppsAreNotOrphans(fileName: String) {
        #expect(trace(fileName) == nil)
    }

    @Test(arguments: [
        "com.apple.dt.Xcode", "group.com.apple.notes", "systemgroup.com.apple.x",
        "243LU875E5.groups.com.apple.podcasts",
    ])
    func appleIsNeverAnOrphan(fileName: String) {
        #expect(trace(fileName) == nil)
    }

    @Test(arguments: [
        "homebrew.mxcl.postgresql@17.plist", "com.hackemist.SDImageCache", "com.onevcat.Kingfisher.ImageCache.default",
        "org.swift.swiftpm", "org.webkit.Playwright", "net.java.openjdk.java.plist", "org.cups.printers.plist",
        "org.sparkle-project.Sparkle.Autoupdate.plist", "com.segment.storage.oai.plist", "com.android.Emulator.plist",
        "com.microsoft.autoupdate2", "com.microsoft.office.plist", "com.microsoft.shared.plist",
        "com.google.Keystone.Agent.plist", "com.google.GoogleUpdater", "com.google.Chrome.app.abcdef",
        "com.plausiblelabs.crashreporter.data", "com.jetbrains.jbr.java.plist", "io.sentry.cache",
    ])
    func sharedPartsAreNotOrphans(fileName: String) {
        #expect(trace(fileName) == nil)
    }

    @Test(arguments: [
        "warp.log.old", "main.kts.compiled.cache", "PhotosUpgrade.aapbz.old", "jetbrains.ws.243.plist", "mkcert",
        "com.example", "default.store.shm", "go",
    ])
    func otherNamesProveNothing(fileName: String) {
        #expect(trace(fileName) == nil)
    }

    @Test(arguments: ["remove.bg-desktop", "Figma", "figma-desktop", "ChatGPT Helper", "codex", "OpenAI"])
    func folderNamedLikeAnInstalledAppIsClaimed(name: String) {
        #expect(rules.isClaimed(folderNamed: name))
    }

    @Test(arguments: ["Trae", "Octoparse8", "Cursor"])
    func otherFoldersAreNotClaimed(name: String) {
        #expect(!rules.isClaimed(folderNamed: name))
    }

    @Test func declaredUpdaterFolderIsClaimed() {
        #expect(rules.isClaimed(updaterFolder: "removebg-updater"))
        #expect(rules.isClaimed(updaterFolder: "figma-updater"))
        #expect(!rules.isClaimed(updaterFolder: "antigravity-updater"))
    }
}

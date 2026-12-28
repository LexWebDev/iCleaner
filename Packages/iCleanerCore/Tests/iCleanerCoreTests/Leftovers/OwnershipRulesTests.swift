import Foundation
import Testing

@testable import iCleanerCore

struct RuleCase: Sendable, CustomTestStringConvertible {
    let target: AppIdentity
    var others: [AppIdentity] = []
    let file: String
    let kind: LocationKind
    let expected: RuleVerdict?

    var testDescription: String { "\(target.displayName): \(file)" }
}

struct OwnershipRulesTests {
    private static func rules(for target: AppIdentity, others: [AppIdentity] = []) -> OwnershipRules {
        let apps = [target] + others

        return OwnershipRules(target: target, installed: InstalledApps(listed: apps, all: apps))
    }

    private static let certainCases: [RuleCase] = [
        RuleCase(target: KnownApps.figma, file: "Figma", kind: .applicationSupport, expected: .certain(.dataFolder)),
        RuleCase(
            target: KnownApps.figma, file: "com.figma.Desktop.ShipIt", kind: .caches,
            expected: .certain(.bundleIdentifier)),
        RuleCase(
            target: KnownApps.figma, file: "com.figma.agent", kind: .caches, expected: .certain(.nestedIdentifier)),
        RuleCase(
            target: KnownApps.vsCode, file: "Code", kind: .applicationSupport, expected: .certain(.dataFolder)),
        RuleCase(
            target: KnownApps.docker, file: "group.com.docker", kind: .groupContainers,
            expected: .certain(.applicationGroup)),
        RuleCase(
            target: KnownApps.telegram, file: "6N38VWS5BX.ru.keepcoder.Telegram.FocusIntents", kind: .groupContainers,
            expected: .certain(.bundleIdentifier)),
        RuleCase(
            target: KnownApps.app("Мой Редактор", id: "ua.example.editor"),
            file: "Мой Редактор".decomposedStringWithCanonicalMapping, kind: .applicationSupport,
            expected: .certain(.dataFolder)),
    ]

    private static let possibleCases: [RuleCase] = [
        RuleCase(
            target: KnownApps.figma, file: "com.figma.DesktopBeta.dua", kind: .other, expected: .possible(.sameVendor)),
        RuleCase(
            target: KnownApps.figma, file: "Figma_2FD6ACC5-1DB7-57F3-BC27-79AED949D5EC.plist", kind: .other,
            expected: .possible(.nameOnly)),
        RuleCase(target: KnownApps.figma, file: ".figma", kind: .homeDotfiles, expected: .possible(.nameOnly)),
        RuleCase(
            target: KnownApps.vsCode, file: "com.microsoft.VSCodeInsiders", kind: .caches,
            expected: .possible(.sameVendor)),
        RuleCase(
            target: KnownApps.chrome, others: [KnownApps.googleDrive], file: "com.google.GoogleUpdater", kind: .caches,
            expected: .possible(.nestedIdentifier)),
        RuleCase(
            target: KnownApps.chrome, file: "com.google.Chrome.app.abc.plist", kind: .other,
            expected: .possible(.chromeWebApp)),
        RuleCase(
            target: KnownApps.xcode, file: "com.apple.dt.Xcode", kind: .caches, expected: .possible(.bundleIdentifier)),
        RuleCase(
            target: KnownApps.obs, file: "obs-studio", kind: .applicationSupport, expected: .possible(.nameOnly)),
        RuleCase(target: KnownApps.vsCode, file: ".vscode", kind: .homeDotfiles, expected: .possible(.nameOnly)),
        RuleCase(
            target: KnownApps.app("Teamless", id: "com.example.main", nested: ["com.example.tool"]),
            file: "com.example.tool", kind: .caches, expected: .possible(.nestedIdentifier)),
    ]

    private static let foreignCases: [RuleCase] = [
        RuleCase(
            target: KnownApps.figma, others: [KnownApps.notebook], file: "mcp-server-Figma Dev Mode.log", kind: .logs,
            expected: nil),
        RuleCase(
            target: KnownApps.dbngin, others: [KnownApps.tablePlus], file: "com.tinyapp.TablePlus", kind: .caches,
            expected: nil),
        RuleCase(
            target: KnownApps.vsCode, others: [KnownApps.vsCodeInsiders], file: "com.microsoft.VSCodeInsiders",
            kind: .caches, expected: nil),
        RuleCase(
            target: KnownApps.chrome, others: [KnownApps.googleDrive], file: "Google", kind: .applicationSupport,
            expected: nil),
        RuleCase(target: KnownApps.figma, file: "com.apple.finder.plist", kind: .other, expected: nil),
        RuleCase(target: KnownApps.figma, file: "group.com.apple.notes", kind: .groupContainers, expected: nil),
        RuleCase(
            target: KnownApps.app("Go", id: "dev.example.go"), file: "Go", kind: .applicationSupport, expected: nil),
        RuleCase(
            target: KnownApps.app("Desktop", id: "com.github.GitHubClient"), file: "com.github.atom", kind: .caches,
            expected: nil),
        RuleCase(target: KnownApps.figma, file: "com.google.Chrome.app.abc.plist", kind: .other, expected: nil),
        RuleCase(target: KnownApps.obs, file: "obs-studio", kind: .other, expected: nil),
        RuleCase(
            target: KnownApps.obs, others: [KnownApps.app("OBS-Studio", id: "org.other.recorder")],
            file: "obs-studio", kind: .applicationSupport, expected: nil),
        RuleCase(target: KnownApps.figma, file: "Desktop", kind: .applicationSupport, expected: nil),
        RuleCase(
            target: KnownApps.app("Bar", id: "com.acme.acme"), file: "Acme", kind: .applicationSupport, expected: nil),
        RuleCase(
            target: KnownApps.app("Tool", id: "org.example.mobilesync"), file: "MobileSync", kind: .applicationSupport,
            expected: nil),
        RuleCase(
            target: KnownApps.tablePlus,
            others: [KnownApps.app("Other", id: "org.other.app", nested: ["com.tinyapp.kit"])],
            file: "com.tinyapp.kit", kind: .caches, expected: nil),
    ]

    @Test(arguments: certainCases + possibleCases + foreignCases)
    func decidesWhoseFileItIs(ruleCase: RuleCase) {
        let rules = Self.rules(for: ruleCase.target, others: ruleCase.others)

        #expect(rules.verdict(for: ItemKey(fileName: ruleCase.file), in: ruleCase.kind) == ruleCase.expected)
    }

    @Test func secondCopyMakesFilesShared() {
        let rules = Self.rules(for: KnownApps.figma, others: [KnownApps.figmaCopy])

        for file in ["com.figma.Desktop", "Figma"] {
            let verdict = rules.verdict(for: ItemKey(fileName: file), in: .caches)

            #expect(verdict?.certainty == .shared)
            #expect(verdict?.sharedWith == ["Figma"])
        }
    }

    @Test func folderNamedByTheIdentifierOfTwoAppsIsShared() {
        let fork = KnownApps.app("Recorder", id: "org.fork.obs-studio")
        let verdict = Self.rules(for: KnownApps.obs, others: [fork])
            .verdict(for: ItemKey(fileName: "obs-studio"), in: .applicationSupport)

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .nameOnly, sharedWith: ["Recorder"]))
    }

    @Test func groupDeclaredByAnotherAppIsShared() {
        let companion = KnownApps.app("Companion", id: "com.docker.companion", groups: ["group.com.docker"])
        let rules = Self.rules(for: KnownApps.docker, others: [companion])
        let verdict = rules.verdict(for: ItemKey(fileName: "group.com.docker"), in: .groupContainers)

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .applicationGroup, sharedWith: ["Companion"]))
    }

    @Test func ownGroupDeclaredByAnotherAppIsShared() {
        let companion = KnownApps.app("Companion", id: "org.other.app", groups: ["6N38VWS5BX.ru.keepcoder.Telegram"])
        let rules = Self.rules(for: KnownApps.telegram, others: [companion])
        let verdict = rules.verdict(for: ItemKey(fileName: "6N38VWS5BX.ru.keepcoder.Telegram"), in: .groupContainers)

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .bundleIdentifier, sharedWith: ["Companion"]))
    }

    @Test func componentUsedByAnotherAppIsShared() {
        let other = KnownApps.app("Other", id: "com.example.other", nested: ["com.figma.agent"])
        let rules = Self.rules(for: KnownApps.figma, others: [other])
        let verdict = rules.verdict(for: ItemKey(fileName: "com.figma.agent"), in: .caches)

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .nestedIdentifier, sharedWith: ["Other"]))
    }

    @Test func folderNamedAfterTheVendorIsSharedWithItsOtherApps() {
        let zoom = KnownApps.app("Acme", id: "com.acme.main", team: "AAAAAAAAAA")
        let sibling = KnownApps.app("Acme Notes", id: "com.acme.notes", team: "AAAAAAAAAA")
        let verdict = Self.rules(for: zoom, others: [sibling])
            .verdict(for: ItemKey(fileName: "Acme"), in: .applicationSupport)

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .dataFolder, sharedWith: ["Acme Notes"]))
    }

    @Test func offersOnlyTheAppFolderInsideTheVendorFolder() {
        let rules = Self.rules(for: KnownApps.chrome, others: [KnownApps.googleDrive])
        let vendor = ItemKey(fileName: "Google")

        #expect(rules.isVendorFolder(vendor))
        #expect(!rules.isVendorFolder(ItemKey(fileName: "Notebook")))
        #expect(
            rules.verdict(forChild: ItemKey(fileName: "Chrome"), ofVendorFolder: vendor) == .certain(.vendorFolder))
        #expect(rules.verdict(forChild: ItemKey(fileName: "DriveFS"), ofVendorFolder: vendor) == nil)
    }
}

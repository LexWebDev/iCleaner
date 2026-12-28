import Foundation
import Testing

@testable import iCleanerCore

struct OverreachTests {
    private func verdict(
        for file: String,
        in kind: LocationKind,
        target: AppIdentity,
        others: [AppIdentity] = []
    ) -> RuleVerdict? {
        let apps = [target] + others
        let rules = OwnershipRules(target: target, installed: InstalledApps(listed: apps, all: apps))

        return rules.verdict(for: ItemKey(fileName: file), in: kind)
    }

    @Test(arguments: ["com", "com.google"])
    func shortIdentifierDoesNotOwnLongerOnes(identifier: String) {
        let greedy = KnownApps.app("Greedy", id: identifier)

        #expect(verdict(for: "com.google.Chrome", in: .caches, target: greedy) == nil)
    }

    @Test func shortNestedIdentifierDoesNotOwnLongerOnes() {
        let greedy = KnownApps.app("Greedy", id: "org.greedy.app", nested: ["com.google"], team: "AAAAAAAAAA")

        #expect(verdict(for: "com.google.Chrome", in: .caches, target: greedy) == nil)
    }

    @Test func systemFolderIsNotAVendorFolder() {
        let tool = KnownApps.app("Backup", id: "org.mobilesync.tool")
        let rules = OwnershipRules(target: tool, installed: InstalledApps(listed: [tool], all: [tool]))
        let mobileSync = ItemKey(fileName: "MobileSync")

        #expect(!rules.isVendorFolder(mobileSync))
        #expect(rules.verdict(forChild: ItemKey(fileName: "Backup"), ofVendorFolder: mobileSync) == nil)
    }

    @Test func filesOfAppleAppsAreNeverPreselected() {
        #expect(verdict(for: "Xcode", in: .applicationSupport, target: KnownApps.xcode) == .possible(.dataFolder))
    }

    @Test func twoPartIdentifierStillOwnsItsExactFile() {
        let app = KnownApps.app("Tiny", id: "com.tinytool")

        #expect(verdict(for: "com.tinytool.plist", in: .other, target: app) == .certain(.bundleIdentifier))
    }

    @Test func mainIdentifierNestedInAnotherAppIsShared() {
        let suite = KnownApps.app("Design Suite", id: "com.example.suite", nested: ["com.figma.Desktop"])
        let verdict = verdict(for: "com.figma.Desktop", in: .caches, target: KnownApps.figma, others: [suite])

        #expect(verdict == RuleVerdict(certainty: .shared, reason: .bundleIdentifier, sharedWith: ["Design Suite"]))
    }

    @Test(arguments: [
        "com.google.chrome.for.testing.plist", "com.google.Chrome.canary", "com.google.Chrome.beta.helper",
    ])
    func anotherReleaseChannelIsNotTheAppItself(file: String) {
        #expect(verdict(for: file, in: .other, target: KnownApps.chrome) == .possible(.sameVendor))
    }

    @Test func componentWithAChannelNameBelongsToTheApp() {
        let app = KnownApps.app("Main", id: "com.example.main", nested: ["com.example.main.preview"])

        #expect(verdict(for: "com.example.main.preview", in: .containers, target: app) == .certain(.bundleIdentifier))
    }

    @Test func channelAppOwnsItsFiles() {
        let canary = KnownApps.app("Google Chrome Canary", id: "com.google.Chrome.canary")

        #expect(verdict(for: "com.google.Chrome.canary", in: .caches, target: canary) == .certain(.bundleIdentifier))
    }

    @Test(arguments: ["AddressBook", "MobileSync", "Music", "iCloud", "CallHistoryDB", "DiagnosticReports", "Caches"])
    func systemFolderIsNeverMatchedByName(name: String) {
        let impostor = KnownApps.app(name, id: "org.example.impostor")

        for kind in [LocationKind.applicationSupport, .caches, .logs, .homeDotfiles] {
            #expect(verdict(for: name, in: kind, target: impostor) == nil)
        }
    }
}

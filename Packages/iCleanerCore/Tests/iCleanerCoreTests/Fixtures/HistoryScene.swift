import Foundation

@testable import iCleanerCore

/// Zed with a cache and a launch agent, a Trash and a journal, all in a temporary folder.
struct HistoryScene {
    let mac: FakeMac
    let zed: AppIdentity
    let cache: Leftover
    let agent: Leftover

    var trashFolder: URL { mac.root.appending(path: "Trash") }
    var journalFolder: URL { mac.root.appending(path: "Journal") }
    var journal: RemovalJournal { RemovalJournal(folder: journalFolder) }
    var locations: SearchLocations { SearchLocations(home: mac.home, localLibrary: mac.localLibrary) }
    var trash: FakeTrash { FakeTrash(folder: trashFolder, log: EventLog()) }

    var restoreGuard: RestoreGuard {
        RestoreGuard(
            locations: locations, applicationFolders: [mac.applications, mac.home.appending(path: "Applications")],
            trashFolders: [trashFolder], holdingFolder: mac.root.appending(path: "Removed"))
    }

    var history: RemovalHistory { RemovalHistory(folder: journalFolder, guard: restoreGuard) }

    init() throws {
        mac = try FakeMac()
        try mac.addFolder("Trash")
        let bundle = try mac.addApp("Zed", id: "dev.zed.Zed")
        zed = AppIdentity(bundleURL: bundle, bundleIdentifier: "dev.zed.Zed", names: ["Zed"])
        cache = Leftover(
            url: try mac.addFile("home/Library/Caches/dev.zed.Zed"), certainty: .certain, reason: .bundleIdentifier,
            category: .cache)
        agent = Leftover(
            url: try mac.addFile("home/Library/LaunchAgents/dev.zed.Zed.plist"), certainty: .certain,
            reason: .bundleIdentifier)
    }

    @discardableResult
    func removeZed() async -> RemovalReport {
        let remover = AppRemover(
            trash: trash, guard: RemovalGuard(locations: locations, target: zed, webApps: []),
            agents: FakeLaunchAgents(log: EventLog()), journal: journal)

        return await remover.remove(RemovalPlan(app: zed, leftovers: [cache, agent], sharedConfirmed: false))
    }

    @discardableResult
    func clean(_ part: AppPart) async -> RemovalReport {
        let remover = AppRemover(
            trash: trash, guard: RemovalGuard(locations: locations, target: zed, webApps: []),
            agents: FakeLaunchAgents(log: EventLog()), journal: journal)

        return await remover.clean([part], of: zed)
    }

    /// Changes the journal the way a stranger could: by editing its text.
    func editJournal(_ change: (String) -> String) throws {
        for file in try FileManager.default.contentsOfDirectory(at: journalFolder, includingPropertiesForKeys: nil) {
            let text = try String(contentsOf: file, encoding: .utf8)
            try Data(change(text).utf8).write(to: file)
        }
    }
}

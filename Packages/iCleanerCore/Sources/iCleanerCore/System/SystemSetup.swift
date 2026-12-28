import Foundation

extension AppCatalog {
    public static func system(ownIdentifier: String = "dev.alexmiller.iCleaner") -> AppCatalog {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let systemFolders = ["/System", "/Library", "/Volumes", "/private/var"].map { URL(filePath: $0) }

        return AppCatalog(
            roots: [URL(filePath: "/Applications"), home.appending(path: "Applications")],
            systemRoots: [URL(filePath: "/System/Applications")],
            excludedRoots: systemFolders + [home.appending(path: "Library")],
            reader: AppIdentityReader(signatures: CodeSignatureReader()),
            finder: SpotlightAppFinder(),
            ownIdentifier: ownIdentifier
        )
    }
}

extension SearchLocations {
    public static var system: SearchLocations {
        SearchLocations(
            home: FileManager.default.homeDirectoryForCurrentUser,
            localLibrary: URL(filePath: "/Library")
        )
    }
}

extension Trash where Self == FallbackTrash {
    public static var system: FallbackTrash {
        let systemTrash = SystemTrash()
        let finderTrash = FinderTrash(
            finder: FinderScripts(),
            systemTrash: systemTrash,
            localLibrary: URL(filePath: "/Library"),
            holdingFolder: .iCleanerHoldingFolder
        )

        return FallbackTrash(primary: systemTrash, fallback: finderTrash)
    }
}

extension AppRemover {
    public static func system(for app: AppIdentity, webApps: [URL]) -> AppRemover {
        AppRemover(
            trash: .system,
            guard: RemovalGuard(locations: .system, target: app, webApps: webApps),
            agents: SystemLaunchAgents(),
            journal: .system
        )
    }
}

extension OrphanFinder {
    public static var system: OrphanFinder {
        OrphanFinder(locations: .system, registry: SystemAppRegistry(), signatures: CodeSignatureReader())
    }
}

extension OrphanRemover {
    public static var system: OrphanRemover {
        OrphanRemover(
            finder: .system, locations: .system, trash: .system, agents: SystemLaunchAgents(), journal: .system)
    }
}

extension RemovalJournal {
    static var system: RemovalJournal { RemovalJournal(folder: .iCleanerJournal) }
}

extension Restorer {
    public static var system: Restorer { Restorer(trash: .system, journal: .system) }
}

extension RemovalHistory {
    public static var system: RemovalHistory {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return RemovalHistory(
            folder: .iCleanerJournal,
            guard: RestoreGuard(
                locations: .system,
                applicationFolders: [URL(filePath: "/Applications"), home.appending(path: "Applications")],
                trashFolders: [home.appending(path: ".Trash")],
                holdingFolder: .iCleanerHoldingFolder
            )
        )
    }
}

extension URL {
    fileprivate static var iCleanerJournal: URL { iCleanerSupport.appending(path: "Journal") }
    fileprivate static var iCleanerHoldingFolder: URL { iCleanerSupport.appending(path: "Removed") }

    fileprivate static var iCleanerSupport: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/iCleaner")
    }
}

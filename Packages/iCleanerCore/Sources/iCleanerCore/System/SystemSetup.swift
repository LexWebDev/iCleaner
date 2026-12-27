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
            holdingFolder: URL.iCleanerSupport.appending(path: "Removed")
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
            journal: RemovalJournal(folder: URL.iCleanerSupport.appending(path: "Journal"))
        )
    }
}

extension URL {
    fileprivate static var iCleanerSupport: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support/iCleaner")
    }
}

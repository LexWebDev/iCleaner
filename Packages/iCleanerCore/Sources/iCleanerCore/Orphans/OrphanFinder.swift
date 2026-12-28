import Foundation

/// Looks for files of apps that are gone. Only in the personal Library: `/Library` serves the whole Mac.
public struct OrphanFinder: Sendable {
    private let locations: SearchLocations
    private let registry: any AppRegistry
    private let reader: LivingClaimsReader

    public init(locations: SearchLocations, registry: any AppRegistry, signatures: any SignatureReading) {
        self.locations = locations
        self.registry = registry
        reader = LivingClaimsReader(signatures: signatures)
    }

    public func find(installed: InstalledApps) async -> OrphanSearch {
        let locations = locations
        let others = await livingClaims(besides: installed)
        let pass = await Task.detached(priority: .userInitiated) {
            var pass = OrphanPass(rules: OrphanRules(installed: installed, others: others), locations: locations)
            pass.run()

            return pass
        }.value

        var groups: [OrphanGroup] = []

        for (id, draft) in pass.drafts where await !isKnown(draft.identifiers) {
            groups.append(draft.group(id: id))
        }

        return OrphanSearch(
            groups: groups.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending },
            unreadable: pass.unreadable)
    }

    private func livingClaims(besides installed: InstalledApps) async -> LivingClaims {
        let libraries = [locations.homeLibrary, locations.localLibrary]
        async let hidden = Task.detached(priority: .userInitiated) { ProgramFolders.programs(in: libraries) }.value
        let programs = await registry.programs() + installed.all.map(\.bundleURL) + hidden

        var claims = await reader.claims(of: programs)
        claims.merge(
            LiveServices.claims(shared: locations.systemServiceFolders, personalAgents: locations.personalAgents))

        return claims
    }

    private func isKnown(_ identifiers: Set<String>) async -> Bool {
        for identifier in Set(identifiers.flatMap(LivingClaims.prefixes)) where await registry.knows(identifier) {
            return true
        }

        return false
    }
}

private struct OrphanPass {
    let rules: OrphanRules
    let locations: SearchLocations
    private(set) var drafts: [String: OrphanDraft] = [:]
    private(set) var unreadable: [URL] = []

    init(rules: OrphanRules, locations: SearchLocations) {
        self.rules = rules
        self.locations = locations
    }

    mutating func run() {
        for location in locations.personal where !Task.isCancelled {
            for item in contents(of: location.url) where !FolderInspector.isSymbolicLink(item) {
                inspect(item, in: location.kind)
            }
        }

        for item in contents(of: locations.nestedUpdaters) where !FolderInspector.isSymbolicLink(item) {
            inspectUpdater(item)
        }
    }

    private mutating func inspect(_ item: URL, in kind: LocationKind) {
        let key = FolderInspector.key(for: item, in: kind)
        let fileName = item.lastPathComponent
        guard !SystemFolderNames.contains(key.name) else { return }

        if let trace = rules.trace(of: key, fileName: fileName) {
            let file = Leftover(
                url: item, certainty: trace.certainty, reason: .bundleIdentifier,
                mayContainDocuments: FolderInspector.mayContainDocuments(item, in: kind), category: kind.category)

            drafts[trace.identifier, default: OrphanDraft(name: trace.name)]
                .add(file, identifier: key.identifier)
        } else if kind == .caches {
            inspectUpdater(item)
        } else if kind == .applicationSupport, !OrphanRules.isIdentifier(key), !rules.isClaimed(folderNamed: fileName),
            EngineFolder.isData(item)
        {
            add(item, named: fileName, reason: .engineFolder, category: .data)
        }
    }

    private mutating func inspectUpdater(_ item: URL) {
        let fileName = item.lastPathComponent
        let suffix = EngineFolder.updaterSuffix
        guard fileName.hasSuffix(suffix), fileName.count > suffix.count, !rules.isClaimed(updaterFolder: fileName)
        else { return }

        add(item, named: String(fileName.dropLast(suffix.count)), reason: .updaterFolder, category: .cache)
    }

    private mutating func add(_ item: URL, named name: String, reason: MatchReason, category: FileCategory) {
        let title = name.prefix(1).uppercased() + name.dropFirst()
        let file = Leftover(url: item, certainty: .possible, reason: reason, category: category)

        drafts[name.lowercased(), default: OrphanDraft(name: title)].add(file)
    }

    private mutating func contents(of folder: URL) -> [URL] {
        guard FolderInspector.presence(of: folder) != .missing else { return [] }

        do {
            // The guard compares paths as they were asked for, and macOS may answer with `/private` in front.
            return try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
                .map { folder.appending(path: $0) }
        } catch {
            unreadable.append(folder)

            return []
        }
    }
}

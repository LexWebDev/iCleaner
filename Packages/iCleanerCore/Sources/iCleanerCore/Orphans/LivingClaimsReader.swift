import Foundation

/// Reads what a program may call its own. Unlike the list of apps, it accepts plug-ins, iPad apps
/// and broken bundles: a program that cannot be read still claims its file name.
struct LivingClaimsReader: Sendable {
    private static let nestedExtensions: Set<String> = ["app", "appex", "xpc", "systemextension"]
    private static let infoPaths = ["Contents/Info.plist", "Info.plist"]
    private static let maximumDepth = 7
    private static let trashFolders: Set<String> = [".Trash", ".Trashes"]

    let signatures: any SignatureReading

    func claims(of programs: [URL]) async -> LivingClaims {
        await withTaskGroup(of: LivingClaims.self) { group in
            for program in Self.outermost(programs) {
                group.addTask { claims(of: program) }
            }

            return await group.reduce(into: LivingClaims()) { $0.merge($1) }
        }
    }

    private func claims(of program: URL) -> LivingClaims {
        var claims = ownClaims(of: program)
        let enumerator = FileManager.default.enumerator(at: program, includingPropertiesForKeys: nil)

        while let item = enumerator?.nextObject() as? URL {
            if let level = enumerator?.level, level >= Self.maximumDepth {
                enumerator?.skipDescendants()
            }
            if Self.nestedExtensions.contains(item.pathExtension.lowercased()) {
                claims.merge(ownClaims(of: item))
            }
        }

        return claims
    }

    private func ownClaims(of bundle: URL) -> LivingClaims {
        let info = Self.infoPaths.lazy.compactMap { Self.plist(at: bundle.appending(path: $0)) }.first
        let names = [
            bundle.deletingPathExtension().lastPathComponent, info?["CFBundleDisplayName"] as? String,
            info?["CFBundleName"] as? String,
        ]

        return LivingClaims(
            identifiers: [info?["CFBundleIdentifier"] as? String].compactMap(\.self),
            names: names.compactMap(\.self).filter { !$0.isEmpty },
            groups: signatures.signature(of: bundle)?.applicationGroups ?? [])
    }

    static func plist(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url) else { return nil }

        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    /// Nested apps are read together with the outer one. Apps in the Trash are gone, Apple's own are never offered.
    private static func outermost(_ programs: [URL]) -> Set<URL> {
        let outer = programs.filter { program in
            let parents = program.deletingLastPathComponent().pathComponents

            return !program.path.hasPrefix("/System/") && trashFolders.isDisjoint(with: parents)
                && !parents.contains { $0.hasSuffix(".app") }
        }

        return Set(outer.map(\.standardizedFileURL))
    }
}

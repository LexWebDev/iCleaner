import Foundation

/// Background services work without an app in `/Applications`, so they speak for their company too.
enum LiveServices {
    static func claims(shared folders: [URL], personalAgents: URL) -> LivingClaims {
        let services = folders.flatMap(contents) + contents(of: personalAgents).filter(isAlive)
        let identifiers = services.flatMap { service in
            [ItemKey(fileName: service.lastPathComponent).identifier, label(of: service)].compactMap(\.self)
        }

        return LivingClaims(identifiers: identifiers)
    }

    /// An agent that starts a missing program is a leftover. If that cannot be found out, it is alive.
    private static func isAlive(_ agent: URL) -> Bool {
        guard let values = LivingClaimsReader.plist(at: agent),
            let program = values["Program"] as? String ?? (values["ProgramArguments"] as? [String])?.first,
            program.hasPrefix("/")
        else { return true }

        return FolderInspector.presence(of: URL(filePath: program)) != .missing
    }

    private static func label(of service: URL) -> String? {
        guard service.pathExtension == "plist" else { return nil }

        return LivingClaimsReader.plist(at: service)?["Label"] as? String
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }
}

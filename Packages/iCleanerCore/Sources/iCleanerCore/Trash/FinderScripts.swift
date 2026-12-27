import Foundation

public protocol FinderScripting: Sendable {
    func move(_ urls: [URL], to folder: URL) async throws(TrashError)
    func delete(_ urls: [URL]) async throws(TrashError) -> [URL?]
}

/// Talks to Finder through `osascript`. Paths are passed as arguments and never become part of the script.
public struct FinderScripts: FinderScripting {
    private static let lineMark = ">"

    /// A plain `as alias` follows links. This one stops when it leads anywhere but the requested path.
    static let checkedAliasHandler = """
        on checkedAlias(itemPath)
          set itemAlias to (POSIX file itemPath) as alias
          set realPath to POSIX path of itemAlias
          if realPath ends with "/" and (count realPath) > 1 then set realPath to text 1 thru -2 of realPath
          considering case
            if realPath is not itemPath then error "The file has been replaced: " & itemPath number 9001
          end considering
          return itemAlias
        end checkedAlias
        """

    private static let moveScript = """
        on run argv
          set destinationFolder to my checkedAlias(item 1 of argv)
          set targets to {}
          repeat with itemPath in (rest of argv)
            set end of targets to my checkedAlias(contents of itemPath)
          end repeat
          with timeout of 600 seconds
            tell application "Finder" to move targets to destinationFolder
          end timeout
          return ""
        end run
        """

    private static let deleteScript = """
        on run argv
          set targets to {}
          repeat with itemPath in argv
            set end of targets to my checkedAlias(contents of itemPath)
          end repeat
          with timeout of 600 seconds
            tell application "Finder" to set trashedItems to delete targets
          end timeout
          set output to ""
          try
            if class of trashedItems is not list then set trashedItems to {trashedItems}
            repeat with trashedItem in trashedItems
              set itemLocation to ""
              try
                tell application "Finder" to set itemLocation to POSIX path of (trashedItem as alias)
              end try
              set output to output & ">" & itemLocation & linefeed
            end repeat
          end try
          return output
        end run
        """

    private let runScript: @Sendable ([String]) async -> CommandResult

    public init() {
        self.init { await CommandRunner.run("/usr/bin/osascript", $0) }
    }

    init(runScript: @escaping @Sendable ([String]) async -> CommandResult) {
        self.runScript = runScript
    }

    public func move(_ urls: [URL], to folder: URL) async throws(TrashError) {
        _ = try await run(Self.moveScript, paths: [folder] + urls)
    }

    public func delete(_ urls: [URL]) async throws(TrashError) -> [URL?] {
        let output = try await run(Self.deleteScript, paths: urls)
        let places = output.split(separator: "\n").filter { $0.hasPrefix(Self.lineMark) }.map { $0.dropFirst() }

        // An incomplete answer cannot be matched to files, and a wrong match is worse than none.
        guard places.count == urls.count else { return urls.map { _ in nil } }

        return places.map { $0.isEmpty ? nil : URL(filePath: String($0)) }
    }

    private func run(_ script: String, paths: [URL]) async throws(TrashError) -> String {
        let result = await runScript(["-e", Self.checkedAliasHandler + "\n" + script] + paths.map(Self.path(of:)))
        guard result.status == 0 else { throw Self.error(from: result.errorText) }

        return result.output
    }

    static func path(of url: URL) -> String {
        let folder = FileIdentity.realFolder(of: url) ?? url.deletingLastPathComponent().path(percentEncoded: false)

        return (folder == "/" ? "" : folder.withoutTrailingSlash) + "/" + url.lastPathComponent
    }

    private static func error(from text: String) -> TrashError {
        if text.contains("(-128)") { return .cancelled }
        if text.contains("(-1743)") { return .automationDenied }
        if text.contains("(9001)") { return .changedSinceRemoval }

        return .failed(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

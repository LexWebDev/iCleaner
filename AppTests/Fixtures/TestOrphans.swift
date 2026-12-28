import Foundation
import iCleanerCore

enum TestOrphans {
    static let trae = group(
        "Trae", id: "trae", ["Application Support/Trae"], certainty: .possible, reason: .engineFolder, daysAgo: 20)
    static let spotify = group(
        "Spotify", id: "com.spotify",
        ["HTTPStorages/com.spotify.client", "Preferences/com.spotify.client.plist"], daysAgo: 1_600)
    static let atlas = group(
        "Atlas", id: "com.openai.atlas", ["Application Support/com.openai.atlas"], certainty: .possible, daysAgo: 230)

    static let sizes: [URL: Int64] = [
        trae.files[0].url: 504_000_000, atlas.files[0].url: 153_000_000, spotify.files[0].url: 3_000_000,
        spotify.files[1].url: 4_000,
    ]

    private static func group(
        _ name: String, id: String, _ paths: [String], certainty: Certainty = .certain,
        reason: MatchReason = .bundleIdentifier, daysAgo: Double
    ) -> OrphanGroup {
        let files = paths.map { path in
            Leftover(
                url: URL.homeDirectory.appending(path: "Library/\(path)"), certainty: certainty, reason: reason)
        }

        return OrphanGroup(id: id, name: name, files: files, modified: .now.addingTimeInterval(-86_400 * daysAgo))
    }
}

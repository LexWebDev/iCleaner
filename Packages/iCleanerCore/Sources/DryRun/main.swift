import Foundation
import iCleanerCore

// Usage: icleaner-dryrun [part of an app name | --totals]. Sizes are shown only for a named app: slow to count.

let query = CommandLine.arguments.dropFirst().first?.lowercased()
let homePath = FileManager.default.homeDirectoryForCurrentUser.path
let installed = await AppCatalog.system().load()
let scanner = LeftoverScanner(locations: .system)

if query == "--totals" {
    let started = ContinuousClock.now
    for await footprint in FootprintMeter(scanner: scanner).footprints(of: installed) {
        let size = footprint.bytes?.formatted(.byteCount(style: .file)) ?? "-"
        print("\(ContinuousClock.now - started)\t\(footprint.url.lastPathComponent)\t\(size)")
    }
    exit(0)
}

let apps = installed.listed.filter { query == nil || $0.displayName.lowercased().contains(query ?? "") }
let partFinder = PartFinder()
var unreadableFolders: Set<String> = []
var refusals = 0
var nestedCount = 0

for app in apps {
    print("\n# \(app.displayName) (\(app.bundleIdentifier))")
    let removalGuard = RemovalGuard(locations: .system, target: app, webApps: installed.chromeWebApps)

    for await event in scanner.scan(app, installed: installed) {
        switch event {
        case .unreadable(let folder):
            unreadableFolders.insert(folder.path)
        case .found(let leftover) where leftover.reason != .application:
            let size = query == nil ? nil : await DirectorySizer().allocatedSize(of: leftover.url)
            print(describe(leftover, size: size))
            report(whether: { try removalGuard.check(leftover.url) }, passes: leftover.url)

            for part in await partFinder.nestedParts(of: leftover) {
                nestedCount += 1
                print("  внутри\t\(part.category)\t\(part.url.path.replacingOccurrences(of: homePath, with: "~"))")
                report(whether: { try removalGuard.check(part) }, passes: part.url)
            }
        case .found:
            continue
        }
    }
}

print("\nНе удалось прочитать: \(unreadableFolders.sorted())")
print("Вложенных кэшей и журналов: \(nestedCount). Проверка пути отказала: \(refusals)")

@MainActor
func report(whether check: () throws -> Void, passes url: URL) {
    guard (try? check()) == nil else { return }

    refusals += 1
    print("  ОТКАЗ\t\(url.path)")
}

func describe(_ leftover: Leftover, size: Int64?) -> String {
    let path = leftover.url.path.replacingOccurrences(of: homePath, with: "~")
    let sharing = leftover.sharedWith.isEmpty ? "" : " | общий с: \(leftover.sharedWith.joined(separator: ", "))"
    let documents = leftover.mayContainDocuments ? " | может содержать документы" : ""
    let formattedSize = size?.formatted(.byteCount(style: .file)) ?? "-"

    return "\(leftover.certainty)\t\(leftover.reason)\t\(formattedSize)\t\(path)\(sharing)\(documents)"
}

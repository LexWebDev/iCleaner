import Foundation
import iCleanerCore

struct MovedGroup: Identifiable, Equatable {
    let category: FileCategory
    let bytes: Int64?

    var id: FileCategory { category }

    static func groups(of urls: [URL], in request: RemovalRequest) -> [MovedGroup] {
        let pieces = urls.flatMap { pieces(of: $0, in: request) }

        return FileCategory.allCases.compactMap { category in
            let own = pieces.filter { $0.category == category }
            guard !own.isEmpty else { return nil }
            let known = own.compactMap(\.bytes)

            return MovedGroup(category: category, bytes: known.isEmpty ? nil : known.reduce(0, +))
        }
    }

    private static func pieces(of url: URL, in request: RemovalRequest) -> [MovedGroup] {
        let size = request.sizes[url]

        if url == request.app.bundleURL { return [MovedGroup(category: .application, bytes: size)] }
        if let part = request.parts.first(where: { $0.url == url }), request.mode == .clean {
            return [MovedGroup(category: part.category, bytes: size)]
        }

        let nested = request.nestedParts
            .filter { $0.leftover.url == url }
            .map { MovedGroup(category: $0.category, bytes: request.sizes[$0.url]) }
        let rest = size.map { max(0, $0 - nested.compactMap(\.bytes).reduce(0, +)) }
        let category = request.leftovers.first { $0.url == url }?.category ?? .data

        return [MovedGroup(category: category, bytes: rest)] + nested
    }
}

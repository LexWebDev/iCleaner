import Foundation
import iCleanerCore

enum PageMode: CaseIterable {
    case remove
    case clean
}

enum TickState {
    case on
    case off
    case mixed
}

struct FileGroup: Identifiable, Equatable {
    enum Kind: Hashable {
        case category(FileCategory)
        case possible
        case shared
    }

    let kind: Kind
    let parts: [AppPart]

    var id: Kind { kind }

    static func groups(of leftovers: [Leftover], nested: [AppPart], mode: PageMode) -> [FileGroup] {
        let certainParts = leftovers.filter { $0.certainty == .certain }.map(AppPart.init) + nested
        let byCategory = FileCategory.allCases
            .filter { mode == .remove || $0.isCleanable }
            .map { category in
                FileGroup(kind: .category(category), parts: certainParts.filter { $0.category == category })
            }
        guard mode == .remove else { return byCategory.filter { !$0.parts.isEmpty } }

        let doubtful = [(Kind.possible, Certainty.possible), (.shared, .shared)].map { kind, certainty in
            FileGroup(kind: kind, parts: leftovers.filter { $0.certainty == certainty }.map(AppPart.init))
        }

        return (byCategory + doubtful).filter { !$0.parts.isEmpty }
    }
}

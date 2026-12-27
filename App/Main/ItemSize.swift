import Foundation
import iCleanerCore

enum ItemSize: Equatable {
    case pending
    case unknown
    case known(Int64)
}

struct SizeTable {
    private var sizes: [URL: ItemSize] = [:]

    subscript(url: URL) -> ItemSize {
        sizes[url] ?? .pending
    }

    mutating func record(_ measured: MeasuredSize) {
        sizes[measured.url] = measured.bytes.map(ItemSize.known) ?? .unknown
    }

    func total(of urls: Set<URL>) -> Int64 {
        urls.reduce(0) { total, url in
            if case .known(let bytes) = self[url] { total + bytes } else { total }
        }
    }
}

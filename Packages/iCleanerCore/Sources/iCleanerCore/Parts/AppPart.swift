import Foundation

public enum FileCategory: String, Codable, Sendable, CaseIterable {
    case application
    case cache
    case media
    case data
    case logs

    public var isCleanable: Bool {
        switch self {
        case .cache, .media, .logs: true
        case .application, .data: false
        }
    }
}

public struct AppPart: Sendable, Hashable, Identifiable {
    public let url: URL
    public let category: FileCategory
    public let leftover: Leftover

    public var id: URL { url }

    public var isNested: Bool { url != leftover.url }

    public init(_ leftover: Leftover) {
        self.init(url: leftover.url, category: leftover.category, leftover: leftover)
    }

    public init(url: URL, category: FileCategory, leftover: Leftover) {
        self.url = url
        self.category = category
        self.leftover = leftover
    }
}

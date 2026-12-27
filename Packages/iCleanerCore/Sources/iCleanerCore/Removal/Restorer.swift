import Foundation

public struct Restorer: Sendable {
    private let trash: any Trash

    public init(trash: any Trash) {
        self.trash = trash
    }

    public func restore(_ report: RemovalReport) async -> [URL: TrashError] {
        guard !report.moved.isEmpty else { return [:] }

        return await trash.restore(report.moved).compactMapValues { result in
            if case .failure(let error) = result { error } else { nil }
        }
    }
}

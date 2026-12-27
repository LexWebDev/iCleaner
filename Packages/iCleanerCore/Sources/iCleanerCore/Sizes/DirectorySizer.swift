import Foundation

public struct MeasuredSize: Sendable, Equatable {
    public let url: URL
    public let bytes: Int64?

    public init(url: URL, bytes: Int64?) {
        self.url = url
        self.bytes = bytes
    }
}

public struct DirectorySizer: Sendable {
    private static let sizeKeys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
    private static let simultaneousItems = 3
    private static let blockSize: Int64 = 512

    public init() {}

    public func sizes(of urls: [URL]) -> AsyncStream<MeasuredSize> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .medium) {
                await withTaskGroup(of: MeasuredSize.self) { group in
                    var remaining = urls.makeIterator()

                    for url in (0..<Self.simultaneousItems).compactMap({ _ in remaining.next() }) {
                        group.addTask { await measure(url) }
                    }

                    for await measured in group {
                        guard !Task.isCancelled else { break }
                        continuation.yield(measured)

                        if let url = remaining.next() {
                            group.addTask { await measure(url) }
                        }
                    }
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    @concurrent
    public func allocatedSize(of url: URL) async -> Int64? {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values?.isDirectory == true, values?.isSymbolicLink != true else { return size(ofFile: url) }

        guard (try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) != nil else {
            return nil
        }

        return size(ofFolder: url.path(percentEncoded: false))
    }

    /// `fts` reads sizes together with names, twice as fast as `FileManager`. It never follows links here.
    private func size(ofFolder path: String) -> Int64 {
        guard let root = strdup(path) else { return 0 }
        defer { free(root) }
        var roots: [UnsafeMutablePointer<CChar>?] = [root, nil]
        guard let tree = fts_open(&roots, FTS_PHYSICAL | FTS_NOCHDIR, nil) else { return 0 }
        defer { fts_close(tree) }
        var total: Int64 = 0

        while !Task.isCancelled, let entry = fts_read(tree) {
            guard entry.pointee.fts_info == UInt16(FTS_F), let information = entry.pointee.fts_statp else { continue }
            total += Int64(information.pointee.st_blocks) * Self.blockSize
        }

        return total
    }

    private func measure(_ url: URL) async -> MeasuredSize {
        MeasuredSize(url: url, bytes: await allocatedSize(of: url))
    }

    private func size(ofFile url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: Self.sizeKeys), values.isRegularFile == true else {
            return 0
        }

        return Int64(values.totalFileAllocatedSize ?? 0)
    }
}

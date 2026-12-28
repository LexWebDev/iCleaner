import Foundation

public struct MeasuredSize: Sendable, Equatable {
    public let url: URL
    public let bytes: Int64?
    /// The newest change anywhere inside, not only of the folder itself.
    public let modified: Date?

    public init(url: URL, bytes: Int64?, modified: Date? = nil) {
        self.url = url
        self.bytes = bytes
        self.modified = modified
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
        await measure(url).bytes
    }

    /// `fts` reads sizes together with names, twice as fast as `FileManager`. It never follows links here.
    private func measure(folder url: URL) -> MeasuredSize {
        let nothing = MeasuredSize(url: url, bytes: 0)
        guard let root = strdup(url.path(percentEncoded: false)) else { return nothing }
        defer { free(root) }
        var roots: [UnsafeMutablePointer<CChar>?] = [root, nil]
        guard let tree = fts_open(&roots, FTS_PHYSICAL | FTS_NOCHDIR, nil) else { return nothing }
        defer { fts_close(tree) }
        var total: Int64 = 0
        var newest = 0

        while !Task.isCancelled, let entry = fts_read(tree) {
            let kind = Int32(entry.pointee.fts_info)
            guard kind == FTS_F || kind == FTS_D, let information = entry.pointee.fts_statp else { continue }
            newest = max(newest, information.pointee.st_mtimespec.tv_sec)

            guard kind == FTS_F else { continue }
            total += Int64(information.pointee.st_blocks) * Self.blockSize
        }

        let modified = newest > 0 ? Date(timeIntervalSince1970: TimeInterval(newest)) : nil

        return MeasuredSize(url: url, bytes: total, modified: modified)
    }

    @concurrent
    private func measure(_ url: URL) async -> MeasuredSize {
        let values = try? url.resourceValues(
            forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey])
        guard values?.isDirectory == true, values?.isSymbolicLink != true else {
            return MeasuredSize(url: url, bytes: size(ofFile: url), modified: values?.contentModificationDate)
        }

        guard (try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) != nil else {
            return MeasuredSize(url: url, bytes: nil)
        }

        return measure(folder: url)
    }

    private func size(ofFile url: URL) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: Self.sizeKeys), values.isRegularFile == true else {
            return 0
        }

        return Int64(values.totalFileAllocatedSize ?? 0)
    }
}

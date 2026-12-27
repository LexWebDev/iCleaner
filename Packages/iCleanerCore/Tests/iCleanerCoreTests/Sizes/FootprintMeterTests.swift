import Foundation
import Testing

@testable import iCleanerCore

struct FootprintMeterTests {
    @Test func countsTheAppWithWhatIsTickedForIt() async throws {
        let mac = try FakeMac()
        let bundle = try mac.addApp("Zed", id: "dev.zed.Zed")
        try mac.addFile("home/Library/Caches/dev.zed.Zed/cache.bin", contents: Data(repeating: 1, count: 300_000))
        try mac.addFile("home/.config/zed/only-possible.bin", contents: Data(repeating: 1, count: 900_000))
        let zed = AppIdentity(bundleURL: bundle, bundleIdentifier: "dev.zed.Zed", names: ["Zed"])
        let locations = SearchLocations(home: mac.home, localLibrary: mac.localLibrary)
        let meter = FootprintMeter(scanner: LeftoverScanner(locations: locations))

        let installed = InstalledApps(listed: [zed], all: [zed])
        let sizes = await meter.footprints(of: installed).reduce(into: [URL: Int64?]()) { $0[$1.url] = $1.bytes }

        let bytes = try #require(sizes[bundle] ?? nil)
        #expect(bytes >= 300_000)
        #expect(bytes < 900_000)
    }
}

import AppKit
import SwiftUI

@main
enum Launch {
    static func main() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

        if isRunningTests {
            TestHost.main()
        } else {
            iCleanerApp.main()
        }
    }
}

private struct TestHost: App {
    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        Settings { EmptyView() }
    }
}

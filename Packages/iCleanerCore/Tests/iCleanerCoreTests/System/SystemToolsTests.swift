import Foundation
import Synchronization
import Testing

@testable import iCleanerCore

struct SystemToolsTests {
    @Test func bootoutUsesTheUserSession() async {
        let calls = Mutex<[[String]]>([])
        let agents = SystemLaunchAgents(userID: 501) { arguments in
            calls.withLock { $0.append(arguments) }
        }

        await agents.bootout(URL(filePath: "/Users/me/Library/LaunchAgents/dev.zed.Zed.plist"))

        #expect(calls.withLock { $0 } == [["bootout", "gui/501", "/Users/me/Library/LaunchAgents/dev.zed.Zed.plist"]])
    }

    @Test(arguments: [
        ("/Applications/Zed.app", true),
        ("/Applications/Zed.app/Contents/Helpers/Agent.app", true),
        ("/Applications/Zed.app.backup/Other.app", false),
        ("/Applications/Zed Preview.app", false),
    ])
    func recognisesProcessesOfTheApp(process: String, expected: Bool) {
        let app = URL(filePath: "/Applications/Zed.app", directoryHint: .isDirectory)

        #expect(SystemRunningApps.isPart(URL(filePath: process), of: app) == expected)
    }
}

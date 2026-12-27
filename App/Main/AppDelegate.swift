import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var removal: RemovalModel?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let canQuit = removal?.canQuitNow { sender.terminate(nil) } ?? true

        return canQuit ? .terminateNow : .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

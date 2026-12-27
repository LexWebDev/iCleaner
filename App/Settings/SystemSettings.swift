import AppKit

enum SystemSettings {
    static func openDiskAccess() {
        open("Privacy_AllFiles")
    }

    static func openAutomation() {
        open("Privacy_Automation")
    }

    static func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private static func open(_ page: String) {
        let address = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(page)"
        guard let settings = URL(string: address) else { return }

        NSWorkspace.shared.open(settings)
    }
}

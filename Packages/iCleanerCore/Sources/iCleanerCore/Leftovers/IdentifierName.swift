import Foundation

/// The last word of an identifier. Some apps name folders after it: `com.obsproject.obs-studio` keeps
/// its data in `obs-studio`, `com.microsoft.VSCode` in `.vscode`. A weak clue, never a certain one.
enum IdentifierName {
    private static let genericNames: Set<String> = [
        "agent", "app", "application", "beta", "browser", "client", "desktop", "dev", "editor", "electron", "helper",
        "ios", "launcher", "mac", "macos", "main", "nightly", "osx", "preview", "script", "stable", "studio",
    ]

    static func name(of app: AppIdentity) -> String? {
        let parts = app.bundleIdentifier.split(separator: ".").map(String.init)
        guard parts.count >= 3, let last = parts.last else { return nil }

        let name = ItemKey.normalize(last)
        let isVendorName = name == VendorNames(app: app).vendor
        let isUsable = name.count >= SearchLocations.minimumNameLength && !genericNames.contains(name)

        return isUsable && !isVendorName ? name : nil
    }
}

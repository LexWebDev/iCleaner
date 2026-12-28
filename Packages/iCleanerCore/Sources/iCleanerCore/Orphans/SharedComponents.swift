import Foundation

/// Identifiers that belong to libraries, developer tools and updaters. Many apps use them at once,
/// so a missing owner says nothing. When in doubt, add a name here: a missed leftover is harmless.
enum SharedComponents {
    private static let prefixes = [
        "com.amplitude", "com.android", "com.bugsnag", "com.crashlytics", "com.docker", "com.electron", "com.facebook",
        "com.firebase", "com.github", "com.google.chrome.app", "com.google.firebase", "com.google.gct",
        "com.google.googleupdater", "com.google.keystone", "com.googleusercontent", "com.hackemist",
        "com.installbuilder", "com.jetbrains", "com.launchdarkly", "com.microsoft.autoupdate",
        "com.microsoft.edgewebview", "com.microsoft.office", "com.microsoft.onedrive", "com.microsoft.shared",
        "com.microsoft.update", "com.mixpanel", "com.onevcat", "com.oracle", "com.plausiblelabs", "com.segment",
        "io.sentry", "net.java", "net.hockeyapp", "org.chromium", "org.cups", "org.gradle", "org.python",
        "org.sparkle-project", "org.swift", "org.webkit",
    ]

    /// Office and Google apps continue these names without a dot: `com.microsoft.autoupdate2`.
    static func contain(_ identifier: String) -> Bool {
        prefixes.contains { identifier.hasPrefix($0) }
    }
}

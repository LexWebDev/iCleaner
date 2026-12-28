import Foundation

@testable import iCleanerCore

enum KnownApps {
    static let figma = app(
        "Figma",
        id: "com.figma.Desktop",
        nested: ["com.figma.Desktop.helper", "com.figma.agent", "com.figma.universalLinks"],
        team: "T8RA8NE3B7"
    )
    static let figmaCopy = AppIdentity(
        bundleURL: URL(filePath: "/Users/me/Downloads/Figma.app"),
        bundleIdentifier: "com.figma.Desktop",
        names: ["Figma"],
        teamIdentifier: "T8RA8NE3B7"
    )
    static let notebook = app("Notebook", id: "com.example.notebook", team: "ABCDE12345")
    static let tablePlus = app("TablePlus", id: "com.tinyapp.TablePlus", team: "3X57WP8E8V")
    static let dbngin = app("DBngin", id: "com.tinyapp.DBngin", team: "3X57WP8E8V")
    static let chrome = app(
        "Google Chrome",
        id: "com.google.Chrome",
        nested: ["com.google.Chrome.helper", "com.google.GoogleUpdater", "com.google.Keystone.Agent"],
        team: "EQHXZ8M8AV"
    )
    static let googleDrive = app("Google Drive", id: "com.google.drivefs", team: "EQHXZ8M8AV")
    static let vsCode = app("Visual Studio Code", names: ["Code"], id: "com.microsoft.VSCode", team: "UBF8T346G9")
    static let vsCodeInsiders = app(
        "Visual Studio Code - Insiders",
        names: ["Code - Insiders"],
        id: "com.microsoft.VSCodeInsiders",
        team: "UBF8T346G9"
    )
    static let firefox = app("Firefox", id: "org.mozilla.firefox", team: "43AQ936H96")
    static let obs = app("OBS", id: "com.obsproject.obs-studio")
    static let docker = app(
        "Docker",
        id: "com.docker.docker",
        nested: ["com.docker.helper", "com.electron.dockerdesktop"],
        groups: ["group.com.docker"],
        team: "9BNSXJN65R"
    )
    static let telegram = app(
        "Telegram",
        id: "ru.keepcoder.Telegram",
        groups: ["6N38VWS5BX.ru.keepcoder.Telegram"],
        team: "6N38VWS5BX"
    )
    static let xcode = app("Xcode", id: "com.apple.dt.Xcode", team: "59GAB85EFG")

    static func app(
        _ name: String,
        names: [String] = [],
        id: String,
        nested: Set<String> = [],
        groups: Set<String> = [],
        team: String? = nil
    ) -> AppIdentity {
        AppIdentity(
            bundleURL: URL(filePath: "/Applications/\(name).app"),
            bundleIdentifier: id,
            names: [name] + names,
            nestedIdentifiers: nested,
            applicationGroups: groups,
            teamIdentifier: team
        )
    }
}

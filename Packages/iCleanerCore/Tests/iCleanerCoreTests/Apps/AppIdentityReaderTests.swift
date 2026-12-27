import Foundation
import Testing

@testable import iCleanerCore

struct AppIdentityReaderTests {
    private let mac: FakeMac

    init() throws {
        mac = try FakeMac()
    }

    @Test func readsNamesAndNestedIdentifiers() throws {
        let app = try mac.addApp(
            "Figma",
            id: "com.figma.Desktop",
            version: "126.10.13",
            nested: [
                "Frameworks/Figma Helper.app": "com.figma.Desktop.helper",
                "Library/FigmaAgent.app": "com.figma.agent",
            ]
        )

        let identity = try #require(AppIdentityReader(signatures: FakeSignatures()).read(app))

        #expect(identity.bundleIdentifier == "com.figma.Desktop")
        #expect(identity.nestedIdentifiers == ["com.figma.Desktop.helper", "com.figma.agent"])
        #expect(identity.version == "126.10.13")
    }

    @Test func fileNameComesBeforeTheBundleName() throws {
        let app = try mac.addApp("Visual Studio Code", id: "com.microsoft.VSCode", bundleName: "Code")

        let identity = try #require(AppIdentityReader(signatures: FakeSignatures()).read(app))

        #expect(identity.names == ["Visual Studio Code", "Code"])
    }

    @Test func dropsSharedFrameworkIdentifiers() throws {
        let app = try mac.addApp(
            "TablePlus",
            id: "com.tinyapp.TablePlus",
            nested: ["Frameworks/Sparkle.framework/Versions/B/Updater.app": "org.sparkle-project.Sparkle.Updater"]
        )

        let identity = try #require(AppIdentityReader(signatures: FakeSignatures()).read(app))

        #expect(identity.nestedIdentifiers.isEmpty)
    }

    @Test func takesTeamAndGroupsFromTheSignature() throws {
        let app = try mac.addApp("Docker", id: "com.docker.docker")
        let signature = CodeSignature(teamIdentifier: "9BNSXJN65R", applicationGroups: ["group.com.docker"])

        let reader = AppIdentityReader(signatures: FakeSignatures(byAppName: ["Docker": signature]))
        let identity = try #require(reader.read(app))

        #expect(identity.teamIdentifier == "9BNSXJN65R")
        #expect(identity.applicationGroups == ["group.com.docker"])
    }

    @Test func unsignedAppWithoutVersionIsKept() throws {
        let app = try mac.addApp("Yaware", id: "com.yaware.timetracker", version: nil)

        let identity = try #require(AppIdentityReader(signatures: FakeSignatures()).read(app))

        #expect(identity.teamIdentifier == nil)
        #expect(identity.version == nil)
    }

    @Test func brokenInfoPlistIsSkipped() throws {
        try mac.addFile("Applications/Broken.app/Contents/Info.plist", contents: Data("not a plist".utf8))

        let brokenApp = mac.applications.appending(path: "Broken.app")

        #expect(AppIdentityReader(signatures: FakeSignatures()).read(brokenApp) == nil)
    }

    @Test(
        arguments: [
            ("updaterCacheDirName: mjml-app-updater", "mjml-app-updater"),
            ("owner: me\nupdaterCacheDirName: 'zed-updater'\n", "zed-updater"),
            ("updaterCacheDirName: Google", nil),
            ("updaterCacheDirName: ../../Documents/my-updater", nil),
            ("updaterCacheDirName: .hidden-updater", nil),
            ("updaterCacheDirName: -updater", nil),
            ("owner: me", nil),
        ] as [(String, String?)])
    func readsTheUpdateFolderName(contents: String, expected: String?) throws {
        let mac = try FakeMac()
        let app = try mac.addApp("MJML", id: "com.mjmlio.mjmlapp")
        try mac.addFile("Applications/MJML.app/Contents/Resources/app-update.yml", contents: Data(contents.utf8))

        let identity = AppIdentityReader(signatures: FakeSignatures()).read(app)

        #expect(identity?.updaterFolderName == expected)
    }
}

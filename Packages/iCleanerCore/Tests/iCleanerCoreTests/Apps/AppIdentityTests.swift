import Foundation
import Testing
import iCleanerCore

struct AppIdentityTests {
    @Test func displayNameIsTheFirstName() {
        let identity = AppIdentity(
            bundleURL: URL(filePath: "/Applications/Visual Studio Code.app"),
            bundleIdentifier: "com.microsoft.VSCode",
            names: ["Visual Studio Code", "Code"]
        )

        #expect(identity.displayName == "Visual Studio Code")
    }

    @Test func displayNameFallsBackToTheIdentifier() {
        let identity = AppIdentity(
            bundleURL: URL(filePath: "/Applications/Nameless.app"),
            bundleIdentifier: "com.example.nameless",
            names: []
        )

        #expect(identity.displayName == "com.example.nameless")
    }
}

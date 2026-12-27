import Foundation
import Testing

@testable import iCleaner

@MainActor
struct DiskAccessModelTests {
    @Test func asksForAccessUntilDismissed() {
        let model = DiskAccessModel(probe: { false })
        #expect(model.needsIntroduction)
        #expect(!model.needsWarning)

        model.dismiss()

        #expect(!model.needsIntroduction)
        #expect(model.needsWarning)
    }

    @Test func missingFileDoesNotMeanDeniedAccess() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "DiskAccess-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let missing = folder.appending(path: "missing.db")
        let readable = folder.appending(path: "readable.db")
        let locked = folder.appending(path: "locked.db")
        try Data("data".utf8).write(to: readable)
        try Data("data".utf8).write(to: locked)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)

        #expect(DiskAccessModel.canRead(anyOf: [missing, readable]))
        #expect(!DiskAccessModel.canRead(anyOf: [missing, locked]))
        #expect(DiskAccessModel.canRead(anyOf: [missing]))
    }

    @Test func staysQuietOnceAccessIsGranted() {
        var isGranted = false
        let model = DiskAccessModel(probe: { isGranted })
        model.dismiss()

        isGranted = true
        model.refresh()

        #expect(!model.needsIntroduction)
        #expect(!model.needsWarning)
    }
}

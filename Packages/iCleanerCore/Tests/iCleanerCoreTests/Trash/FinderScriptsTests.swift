import Foundation
import Synchronization
import Testing

@testable import iCleanerCore

struct FinderScriptsTests {
    private let odd = URL(filePath: "/tmp/It's \"й\".txt")
    private let plain = URL(filePath: "/tmp/plain/")

    @Test func finderReceivesPathsAsArguments() async throws {
        let calls = Mutex<[[String]]>([])
        let finder = FinderScripts { arguments in
            calls.withLock { $0.append(arguments) }
            return CommandResult(status: 0, output: "", errorText: "")
        }

        try await finder.move([odd, plain], to: URL(filePath: "/tmp/Removed"))

        let recorded = calls.withLock { $0 }
        let arguments = try #require(recorded.first)
        #expect(arguments.suffix(3) == ["/private/tmp/Removed", "/private/tmp/It's \"й\".txt", "/private/tmp/plain"])
        #expect(!arguments.dropLast(3).joined().contains("й"))
    }

    @Test func foldersInTheRootOfTheDiskHaveOneSlash() {
        #expect(FinderScripts.path(of: URL(filePath: "/Applications")) == "/Applications")
        #expect(FinderScripts.path(of: URL(filePath: "/Applications/", directoryHint: .isDirectory)) == "/Applications")
    }

    @Test func scriptRefusesALinkThatAppearedAtTheLastMoment() async throws {
        let mac = try FakeMac()
        let file = try mac.addFile("It's \"й\" Ё.txt")
        let folder = try mac.addFolder("Folder.app")
        let link = mac.root.appending(path: "link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)

        for (item, isAccepted) in [(file, true), (folder, true), (link, false)] {
            let script = FinderScripts.checkedAliasHandler + "\non run argv\nmy checkedAlias(item 1 of argv)\nend run"
            let path = FinderScripts.path(of: item)
            let result = await CommandRunner.run("/usr/bin/osascript", ["-e", script, path])

            #expect((result.status == 0) == isAccepted, "\(item.lastPathComponent): \(result.errorText)")
        }
    }

    @Test func readsWhereFilesWentInOrder() async throws {
        let finder = FinderScripts { _ in
            CommandResult(status: 0, output: ">/Users/me/.Trash/odd.txt\n>\n\n", errorText: "")
        }

        #expect(try await finder.delete([odd, plain]) == [URL(filePath: "/Users/me/.Trash/odd.txt"), nil])
    }

    @Test func incompleteAnswerIsNotGuessed() async throws {
        let finder = FinderScripts { _ in
            CommandResult(status: 0, output: ">/Users/me/.Trash/plain\n\n", errorText: "")
        }

        #expect(try await finder.delete([odd, plain]) == [nil, nil])
    }

    @Test(arguments: [
        ("execution error: User canceled. (-128)", TrashError.cancelled),
        ("execution error: Not authorized to send Apple events to Finder. (-1743)", .automationDenied),
        ("execution error: The file has been replaced: /a (9001)", .changedSinceRemoval),
        ("execution error: Other. (-10000)", .failed("execution error: Other. (-10000)")),
    ])
    func explainsErrors(text: String, expected: TrashError) async {
        let finder = FinderScripts { _ in CommandResult(status: 1, output: "", errorText: text + "\n") }

        await #expect(throws: expected) { try await finder.delete([plain]) }
    }
}

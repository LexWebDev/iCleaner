import Foundation
import Testing
import iCleanerCore

@testable import iCleaner

@MainActor
struct HistoryModelTests {
    @Test func countsOnlyWhatIsStillInTheTrash() async {
        let entry = TestHistory.entry([
            TestHistory.bundle, TestHistory.cache, TestHistory.item("/x", .data, .gone),
        ])
        let sizes: [URL: Int64] = [
            TestHistory.trashed(TestHistory.bundle.original): 300,
            TestHistory.trashed(TestHistory.cache.original): 40,
        ]
        let model = HistoryModel(readEntries: { [entry] }, measure: fixedSizes(sizes))

        await model.load().value

        #expect(model.entries == [entry])
        #expect(!model.isLoading)
        #expect(model.size(of: entry) == .known(340))
        #expect(model.originalSizes(of: entry) == [TestHistory.bundle.original: 300, TestHistory.cache.original: 40])
    }

    @Test func sizeWaitsForEveryFile() {
        let model = HistoryModel(readEntries: { [] }, measure: fixedSizes([:]))

        #expect(model.size(of: TestHistory.entry([TestHistory.bundle])) == .pending)
    }

    @Test(
        arguments: [
            ([.inTrash, .inTrash], HistoryStatus.returnable(2, of: 2)),
            ([.inTrash, .gone, .returned], .returnable(1, of: 3)),
            ([.returned, .returned], .returned(2, of: 2)),
            ([.returned, .gone], .returned(1, of: 2)),
            ([.gone, .gone], .gone),
            ([.unmarked, .gone], .unmarked),
            ([.noAccess, .noAccess], .noAccess),
            ([.refused, .gone], .refused),
            ([.folderMissing], .folderMissing),
            ([], .interrupted),
        ] as [([HistoryItem.State], HistoryStatus)])
    func explainsTheEntry(states: [HistoryItem.State], expected: HistoryStatus) {
        let items = states.enumerated().map { TestHistory.item("/\($0.offset)", .data, $0.element) }

        #expect(HistoryStatus(of: TestHistory.entry(items)) == expected)
    }
}

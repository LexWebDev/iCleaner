@testable import iCleaner

@MainActor
enum TestUpdates {
    static var quiet: UpdateModel { model { _ in } }

    static var available: UpdateModel {
        model { $0.found(NewVersion(number: "0.2.0", changes: "– Вкладка «Обновления»"), install: {}) }
    }

    static var everyPhase: [UpdateModel] {
        [
            available,
            model { $0.checkStarted() },
            model { updates in
                updates.downloadStarted()
                updates.expects(bytes: 100)
                updates.received(bytes: 40)
            },
            UpdateModel(isInstalled: true, whenSettled: { _ in }).changed { $0.ready {} },
            model { $0.notFound() },
            model { $0.failed("Нет соединения с интернетом.") },
            UpdateModel(isInstalled: false, whenSettled: { $0() }),
        ]
    }

    private static func model(_ change: (UpdateModel) -> Void) -> UpdateModel {
        UpdateModel(isInstalled: true, whenSettled: { $0() }).changed(change)
    }
}

extension UpdateModel {
    fileprivate func changed(_ change: (UpdateModel) -> Void) -> UpdateModel {
        change(self)

        return self
    }
}

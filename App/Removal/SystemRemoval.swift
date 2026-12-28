import iCleanerCore

extension RemovalModel {
    static func system(appList: AppListModel) -> RemovalModel {
        RemovalModel(
            runningApps: SystemRunningApps(),
            perform: { request in
                guard request.orphans.isEmpty else {
                    return await OrphanRemover.system.remove(
                        request.orphans, installed: AppCatalog.system().load())
                }
                let remover = AppRemover.system(for: request.app, webApps: appList.installed.chromeWebApps)

                switch request.mode {
                case .remove:
                    let plan = RemovalPlan(
                        app: request.app, leftovers: request.leftovers, sharedConfirmed: request.hasSharedFiles)
                    return await remover.remove(plan)
                case .clean:
                    return await remover.clean(request.parts, of: request.app)
                }
            },
            restore: { await Restorer.system.restore($0) },
            reload: { appList.load() }
        )
    }
}

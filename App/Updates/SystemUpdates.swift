import Foundation

extension UpdateModel {
    static func system(removal: RemovalModel) -> UpdateModel {
        #if DEBUG
            return UpdateModel(isInstalled: true, whenSettled: removal.whenSettled)
        #else
            let isInstalled = InstallLocation.isInstalled(Bundle.main.bundleURL, home: .homeDirectory)
            let model = UpdateModel(isInstalled: isInstalled, whenSettled: removal.whenSettled)
            model.connect(to: UpdateDriver(model: model))

            return model
        #endif
    }
}

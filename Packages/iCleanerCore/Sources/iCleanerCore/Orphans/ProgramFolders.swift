import Foundation

/// Places where programs live without being an app in `/Applications`: plug-ins, settings panes, helpers, games.
enum ProgramFolders {
    private static let names = [
        "Audio/Plug-Ins", "Automator", "ColorPickers", "Extensions", "Input Methods", "Internet Plug-Ins",
        "Mail/Bundles", "PreferencePanes", "PrivilegedHelperTools", "QuickLook", "Screen Savers", "Services",
        "Spotlight", "SystemExtensions", "Application Support", "Application Support/Steam/steamapps/common",
    ]
    private static let programExtensions: Set<String> = [
        "aaxplugin", "action", "app", "appex", "bundle", "clap", "colorpicker", "component", "dpm", "driver", "kext",
        "mailbundle", "mdimporter", "plugin", "prefpane", "qlgenerator", "saver", "service", "systemextension", "vst",
        "vst3", "webplugin", "workflow",
    ]
    private static let maximumDepth = 3

    static func programs(in libraries: [URL]) -> [URL] {
        libraries.flatMap { library in names.flatMap { programs(below: library.appending(path: $0)) } }
    }

    private static func programs(below folder: URL) -> [URL] {
        let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var found: [URL] = []

        while let item = enumerator?.nextObject() as? URL {
            let isProgram = programExtensions.contains(item.pathExtension.lowercased())
            if isProgram {
                found.append(item)
            }
            if isProgram || (enumerator?.level ?? 0) >= maximumDepth {
                enumerator?.skipDescendants()
            }
        }

        return found
    }
}

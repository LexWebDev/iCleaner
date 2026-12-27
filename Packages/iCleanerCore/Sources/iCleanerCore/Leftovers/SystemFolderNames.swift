import Foundation

enum SystemFolderNames {
    private static let names: Set<String> = [
        "accounts", "addressbook", "animoji", "app store", "apple", "assistant", "audio", "backup", "caches",
        "calendars", "callhistorydb", "callhistorytransactions", "clouddocs", "cloudkit", "colorsync", "contacts",
        "controlcenter", "crashreporter", "diagnosticreports", "differentialprivacy", "diskimages", "dock", "facetime",
        "familycircle", "fileprovider", "finder", "fonts", "homekit", "icloud", "icdd", "identityservices", "keychains",
        "knowledge", "logs", "mail", "messages", "metadata", "mobilesync", "music", "notes", "notificationcenter",
        "photos", "podcasts", "preferences", "printers", "quicklook", "reminders", "safari", "screentime",
        "sesstorage", "siri", "spotlight", "stickersd", "suggestions", "sync services", "syncservices", "tipsd",
        "trial",
        "tv", "videosubscriptionsd", "wallpaper", "weather",
    ]

    static func contains(_ normalizedName: String) -> Bool {
        names.contains(normalizedName)
    }
}

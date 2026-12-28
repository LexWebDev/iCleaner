enum OpenPage {
    case apps
    case settings
    case history
    case orphans

    /// Results opened from these pages may close: the history keeps everything.
    var closesResult: Bool { self == .history || self == .orphans }
}

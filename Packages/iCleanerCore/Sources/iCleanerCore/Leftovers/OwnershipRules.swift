import Foundation

public struct RuleVerdict: Sendable, Equatable {
    public let certainty: Certainty
    public let reason: MatchReason
    public let sharedWith: [String]

    static func certain(_ reason: MatchReason) -> RuleVerdict {
        RuleVerdict(certainty: .certain, reason: reason, sharedWith: [])
    }

    static func possible(_ reason: MatchReason) -> RuleVerdict {
        RuleVerdict(certainty: .possible, reason: reason, sharedWith: [])
    }

    static func shared(_ reason: MatchReason, with apps: [ComparableIdentity]) -> RuleVerdict {
        RuleVerdict(certainty: .shared, reason: reason, sharedWith: apps.map(\.app.displayName))
    }
}

public struct OwnershipRules: Sendable {
    private enum Decision {
        case verdict(RuleVerdict)
        case foreign
        case undecided
    }

    private static let applePrefix = "com.apple."
    private static let chromeIdentifier = "com.google.chrome"
    private static let dataFolderKinds: Set<LocationKind> = [.applicationSupport, .caches, .logs]

    private let target: ComparableIdentity
    private let others: [ComparableIdentity]
    private let isAppleTarget: Bool
    private let isChromeTarget: Bool

    public init(target: AppIdentity, installed: InstalledApps) {
        self.target = ComparableIdentity(target)
        others = installed.all.filter { $0.bundleURL != target.bundleURL }.map(ComparableIdentity.init)
        isAppleTarget = target.bundleIdentifier.lowercased().hasPrefix(Self.applePrefix)
        isChromeTarget = target.bundleIdentifier.lowercased() == Self.chromeIdentifier
    }

    public func verdict(for key: ItemKey, in kind: LocationKind) -> RuleVerdict? {
        let checks = [
            checkApple, checkChromeWebApp, checkMainIdentifier, checkGroup, checkNestedIdentifier,
        ]

        for check in checks {
            switch check(key) {
            case .verdict(let verdict): return verdict
            case .foreign: return nil
            case .undecided: continue
            }
        }

        return nameVerdict(for: key, in: kind) ?? identifierNameVerdict(for: key, in: kind) ?? vendorVerdict(for: key)
    }

    public func isVendorFolder(_ key: ItemKey) -> Bool {
        key.name == target.vendor.vendor && !SystemFolderNames.contains(key.name)
    }

    public func verdict(forChild key: ItemKey, ofVendorFolder vendor: ItemKey) -> RuleVerdict? {
        guard isVendorFolder(vendor), target.vendor.namesInsideVendorFolder.contains(key.name) else { return nil }

        let claimants = others.filter { other in
            other.vendor.vendor == vendor.name && other.vendor.namesInsideVendorFolder.contains(key.name)
        }

        return claimants.isEmpty ? .certain(.vendorFolder) : .shared(.vendorFolder, with: claimants)
    }
}

extension OwnershipRules {
    private func checkApple(_ key: ItemKey) -> Decision {
        guard key.identifier.hasPrefix(Self.applePrefix) else { return .undecided }

        let isTargetFile = isAppleTarget && target.mainIdentifier.owns(key.identifier)

        return isTargetFile ? .verdict(.possible(.bundleIdentifier)) : .foreign
    }

    private func checkChromeWebApp(_ key: ItemKey) -> Decision {
        guard key.identifier.hasPrefix(AppCatalog.chromeWebAppPrefix.lowercased()) else { return .undecided }

        return isChromeTarget ? .verdict(.possible(.chromeWebApp)) : .foreign
    }

    private func checkMainIdentifier(_ key: ItemKey) -> Decision {
        let candidates = others.filter { $0.mainIdentifier.owns(key.identifier) }
        let isOwn = target.mainIdentifier.owns(key.identifier)
        guard isOwn || !candidates.isEmpty else { return .undecided }

        let ownLength = target.app.bundleIdentifier.count
        guard isOwn, candidates.allSatisfy({ $0.app.bundleIdentifier.count <= ownLength }) else { return .foreign }

        let coOwners = others.filter { other in
            let isCopy = other.app.bundleIdentifier.count == ownLength && other.mainIdentifier.owns(key.identifier)

            return isCopy || other.declaresGroup(key) || other.hasComponent(key)
        }

        guard coOwners.isEmpty else { return .verdict(.shared(.bundleIdentifier, with: coOwners)) }

        let isAnotherChannel =
            target.mainIdentifier.isContinuedByAnotherChannel(key.identifier) && !target.hasComponent(key)

        return .verdict(isAnotherChannel ? .possible(.sameVendor) : .certain(.bundleIdentifier))
    }

    private func checkGroup(_ key: ItemKey) -> Decision {
        guard target.declaresGroup(key) else { return .undecided }

        let coOwners = others.filter { $0.declaresGroup(key) }

        return .verdict(coOwners.isEmpty ? .certain(.applicationGroup) : .shared(.applicationGroup, with: coOwners))
    }

    private func checkNestedIdentifier(_ key: ItemKey) -> Decision {
        guard target.hasComponent(key) else { return .undecided }

        let coOwners = others.filter { $0.hasComponent(key) }
        guard coOwners.isEmpty else { return .verdict(.shared(.nestedIdentifier, with: coOwners)) }

        let team = target.app.teamIdentifier
        let hasSiblings = team == nil || others.contains { $0.app.teamIdentifier == team }

        return .verdict(hasSiblings ? .possible(.nestedIdentifier) : .certain(.nestedIdentifier))
    }

    private func nameVerdict(for key: ItemKey, in kind: LocationKind) -> RuleVerdict? {
        guard target.names.contains(key.name), !SystemFolderNames.contains(key.name) else { return nil }

        let isVendorName = key.name == target.vendor.vendor
        let isDataFolder = Self.dataFolderKinds.contains(kind)
        let reason: MatchReason = isDataFolder ? .dataFolder : .nameOnly
        let claimants = others.filter { other in
            other.names.contains(key.name) || (isVendorName && isSibling(other))
        }

        if !claimants.isEmpty {
            return .shared(reason, with: claimants)
        }

        return isDataFolder && !isAppleTarget ? .certain(reason) : .possible(reason)
    }

    private func identifierNameVerdict(for key: ItemKey, in kind: LocationKind) -> RuleVerdict? {
        guard key.name == target.identifierName, !SystemFolderNames.contains(key.name),
            kind == .homeDotfiles || Self.dataFolderKinds.contains(kind),
            !others.contains(where: { $0.names.contains(key.name) })
        else { return nil }

        let claimants = others.filter { $0.identifierName == key.name }

        return claimants.isEmpty ? .possible(.nameOnly) : .shared(.nameOnly, with: claimants)
    }

    private func vendorVerdict(for key: ItemKey) -> RuleVerdict? {
        guard let prefix = target.vendor.identifierPrefix, key.identifier.hasPrefix(prefix) else { return nil }

        let isClaimed = others.contains { $0.hasComponent(key) || $0.declaresGroup(key) }

        return isClaimed ? nil : .possible(.sameVendor)
    }
}

extension OwnershipRules {
    private func isSibling(_ other: ComparableIdentity) -> Bool {
        let isSameTeam = target.app.teamIdentifier != nil && other.app.teamIdentifier == target.app.teamIdentifier

        return isSameTeam || other.vendor.vendor == target.vendor.vendor
    }
}

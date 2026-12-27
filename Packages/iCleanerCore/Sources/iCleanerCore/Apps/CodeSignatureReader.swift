import Foundation
import Security

public struct CodeSignature: Sendable {
    public let teamIdentifier: String?
    public let applicationGroups: Set<String>

    public init(teamIdentifier: String?, applicationGroups: Set<String>) {
        self.teamIdentifier = teamIdentifier
        self.applicationGroups = applicationGroups
    }
}

public protocol SignatureReading: Sendable {
    func signature(of bundleURL: URL) -> CodeSignature?
}

public struct CodeSignatureReader: SignatureReading {
    private static let groupsEntitlement = "com.apple.security.application-groups"

    public init() {}

    public func signature(of bundleURL: URL) -> CodeSignature? {
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundleURL as CFURL, [], &staticCode) == errSecSuccess, let staticCode else {
            return nil
        }

        var information: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(staticCode, flags, &information) == errSecSuccess,
            let details = information as? [String: Any]
        else {
            return nil
        }

        let entitlements = details[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        let groups = entitlements?[Self.groupsEntitlement] as? [String]

        return CodeSignature(
            teamIdentifier: details[kSecCodeInfoTeamIdentifier as String] as? String,
            applicationGroups: Set(groups ?? [])
        )
    }
}

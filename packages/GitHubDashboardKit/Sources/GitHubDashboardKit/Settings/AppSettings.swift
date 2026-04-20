import Foundation

public enum NotificationScope: String, Codable, Sendable, CaseIterable {
    case none
    case mineOnly
    case reviewOnly
    case both
}

public enum AppConstants {
    /// Bundled GitHub OAuth App (Device Flow enabled). Client IDs are public by design.
    public static let githubClientId = "Ov23lin7wI7GaLEWXpTP"
}

public struct AppSettings: Codable, Sendable, Equatable {
    public var scope: NotificationScope
    public var enabledKinds: Set<EventKind>
    public var pollingIntervalSeconds: Int
    public var mutedPRIds: Set<String>
    public var oauthClientId: String

    public init(
        scope: NotificationScope = .both,
        enabledKinds: Set<EventKind> = Set(EventKind.allCases),
        pollingIntervalSeconds: Int = 180,
        mutedPRIds: Set<String> = [],
        oauthClientId: String = AppConstants.githubClientId
    ) {
        self.scope = scope
        self.enabledKinds = enabledKinds
        self.pollingIntervalSeconds = pollingIntervalSeconds
        self.mutedPRIds = mutedPRIds
        self.oauthClientId = oauthClientId
    }

    private enum CodingKeys: String, CodingKey {
        case scope, enabledKinds, pollingIntervalSeconds, mutedPRIds, oauthClientId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.scope = try c.decodeIfPresent(NotificationScope.self, forKey: .scope) ?? .both
        self.enabledKinds = try c.decodeIfPresent(Set<EventKind>.self, forKey: .enabledKinds) ?? Set(EventKind.allCases)
        self.pollingIntervalSeconds = try c.decodeIfPresent(Int.self, forKey: .pollingIntervalSeconds) ?? 180
        self.mutedPRIds = try c.decodeIfPresent(Set<String>.self, forKey: .mutedPRIds) ?? []
        let stored = try c.decodeIfPresent(String.self, forKey: .oauthClientId) ?? ""
        // Migrate older installs where the user had an empty (or outdated) client id.
        self.oauthClientId = stored.isEmpty ? AppConstants.githubClientId : stored
    }

    public static let `default` = AppSettings()

    public func allowsCategory(_ category: PRCategory) -> Bool {
        switch scope {
        case .none: return false
        case .mineOnly: return category == .mine || category == .recentlyMerged
        case .reviewOnly: return category == .reviewRequested
        case .both: return true
        }
    }
}

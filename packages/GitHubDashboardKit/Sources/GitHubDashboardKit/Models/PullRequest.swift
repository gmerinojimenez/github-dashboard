import Foundation

public enum PRCategory: String, Codable, Sendable, CaseIterable {
    case mine
    case reviewRequested
    case recentlyMerged
}

public enum RollupState: String, Codable, Sendable {
    case success
    case failure
    case pending
    case error
    case expected
    case unknown

    public static func parse(_ raw: String?) -> RollupState {
        switch raw?.uppercased() {
        case "SUCCESS": return .success
        case "FAILURE": return .failure
        case "PENDING": return .pending
        case "ERROR": return .error
        case "EXPECTED": return .expected
        default: return .unknown
        }
    }
}

public struct CheckSummary: Codable, Sendable, Hashable, Identifiable {
    public var id: String { name + (url ?? "") }
    public let name: String
    public let conclusion: RollupState
    public let url: String?

    public init(name: String, conclusion: RollupState, url: String?) {
        self.name = name
        self.conclusion = conclusion
        self.url = url
    }
}

public struct CommentSummary: Codable, Sendable, Hashable {
    public let id: String
    public let createdAt: Date
    public let authorLogin: String?

    public init(id: String, createdAt: Date, authorLogin: String?) {
        self.id = id
        self.createdAt = createdAt
        self.authorLogin = authorLogin
    }
}

public struct PullRequest: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let number: Int
    public let title: String
    public let url: String
    public let repository: String
    public let authorLogin: String?
    public let reviewers: [String]
    public let isDraft: Bool
    public let category: PRCategory
    public let rollup: RollupState
    public let checks: [CheckSummary]
    public let lastComment: CommentSummary?
    public let isMerged: Bool
    public let mergedAt: Date?
    public let createdAt: Date?
    public let baseRef: String?

    public init(
        id: String,
        number: Int,
        title: String,
        url: String,
        repository: String,
        authorLogin: String?,
        reviewers: [String],
        isDraft: Bool,
        category: PRCategory,
        rollup: RollupState,
        checks: [CheckSummary],
        lastComment: CommentSummary?,
        isMerged: Bool,
        mergedAt: Date?,
        createdAt: Date?,
        baseRef: String?
    ) {
        self.id = id
        self.number = number
        self.title = title
        self.url = url
        self.repository = repository
        self.authorLogin = authorLogin
        self.reviewers = reviewers
        self.isDraft = isDraft
        self.category = category
        self.rollup = rollup
        self.checks = checks
        self.lastComment = lastComment
        self.isMerged = isMerged
        self.mergedAt = mergedAt
        self.createdAt = createdAt
        self.baseRef = baseRef
    }
}

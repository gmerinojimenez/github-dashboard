import Foundation

public enum NotifiableEvent: Sendable, Equatable, Hashable {
    case newComment(prId: String, prTitle: String, repository: String, author: String?)
    case ciFailed(prId: String, prTitle: String, repository: String, failedCheck: String)
    case reviewRequested(prId: String, prTitle: String, repository: String)
    case prMerged(prId: String, prTitle: String, repository: String)
    case postMergeCIFailed(prId: String, prTitle: String, repository: String, failedCheck: String)

    public var prId: String {
        switch self {
        case let .newComment(id, _, _, _),
             let .ciFailed(id, _, _, _),
             let .reviewRequested(id, _, _),
             let .prMerged(id, _, _),
             let .postMergeCIFailed(id, _, _, _):
            return id
        }
    }

    public var kind: EventKind {
        switch self {
        case .newComment: return .comment
        case .ciFailed: return .ciFailed
        case .reviewRequested: return .reviewRequested
        case .prMerged: return .merged
        case .postMergeCIFailed: return .postMergeCIFailed
        }
    }
}

public enum EventKind: String, Codable, Sendable, CaseIterable {
    case comment
    case ciFailed
    case reviewRequested
    case merged
    case postMergeCIFailed
}

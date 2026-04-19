import Foundation

public struct DiffEngine: Sendable {
    public init() {}

    public func events(previous: Snapshot, current: Snapshot) -> [NotifiableEvent] {
        let previousById = Dictionary(uniqueKeysWithValues: previous.pullRequests.map { ($0.id, $0) })
        var result: [NotifiableEvent] = []

        for pr in current.pullRequests {
            let old = previousById[pr.id]

            if let lastComment = pr.lastComment, old?.lastComment?.id != lastComment.id {
                if old != nil || previous.takenAt != .distantPast {
                    result.append(.newComment(
                        prId: pr.id,
                        prTitle: pr.title,
                        repository: pr.repository,
                        author: lastComment.authorLogin
                    ))
                }
            }

            let previousFailedNames = Set((old?.checks ?? []).filter { $0.conclusion == .failure }.map { $0.name })
            for check in pr.checks where check.conclusion == .failure && !previousFailedNames.contains(check.name) {
                let event: NotifiableEvent = pr.isMerged
                    ? .postMergeCIFailed(prId: pr.id, prTitle: pr.title, repository: pr.repository, failedCheck: check.name)
                    : .ciFailed(prId: pr.id, prTitle: pr.title, repository: pr.repository, failedCheck: check.name)
                result.append(event)
            }

            if pr.category == .reviewRequested && old?.category != .reviewRequested {
                result.append(.reviewRequested(prId: pr.id, prTitle: pr.title, repository: pr.repository))
            }

            if pr.isMerged && old?.isMerged == false {
                result.append(.prMerged(prId: pr.id, prTitle: pr.title, repository: pr.repository))
            }
        }

        return result
    }
}

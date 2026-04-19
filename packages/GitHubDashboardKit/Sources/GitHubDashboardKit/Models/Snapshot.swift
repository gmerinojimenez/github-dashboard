import Foundation

public struct Snapshot: Codable, Sendable, Equatable {
    public var takenAt: Date
    public var pullRequests: [PullRequest]

    public init(takenAt: Date = Date(), pullRequests: [PullRequest]) {
        self.takenAt = takenAt
        self.pullRequests = pullRequests
    }

    public static let empty = Snapshot(takenAt: .distantPast, pullRequests: [])
}

import Foundation

public struct Snapshot: Codable, Sendable, Equatable {
    public var takenAt: Date
    public var pullRequests: [PullRequest]
    public var reviewsDoneToday: Int

    public init(takenAt: Date = Date(), pullRequests: [PullRequest], reviewsDoneToday: Int = 0) {
        self.takenAt = takenAt
        self.pullRequests = pullRequests
        self.reviewsDoneToday = reviewsDoneToday
    }

    public static let empty = Snapshot(takenAt: .distantPast, pullRequests: [])
}

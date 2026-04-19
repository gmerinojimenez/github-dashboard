import XCTest
@testable import GitHubDashboardKit

final class DiffEngineTests: XCTestCase {
    private let engine = DiffEngine()

    private func makePR(
        id: String = "PR_1",
        title: String = "Sample",
        repo: String = "acme/app",
        category: PRCategory = .mine,
        checks: [CheckSummary] = [],
        lastCommentId: String? = nil,
        isMerged: Bool = false
    ) -> PullRequest {
        PullRequest(
            id: id,
            number: 1,
            title: title,
            url: "https://example/\(id)",
            repository: repo,
            authorLogin: "me",
            reviewers: [],
            isDraft: false,
            category: category,
            rollup: checks.contains(where: { $0.conclusion == .failure }) ? .failure : .success,
            checks: checks,
            lastComment: lastCommentId.map { CommentSummary(id: $0, createdAt: Date(), authorLogin: "someone") },
            isMerged: isMerged,
            mergedAt: isMerged ? Date() : nil,
            baseRef: "main"
        )
    }

    func testNoEventsOnFirstRunWhenPreviousIsEmpty() {
        let current = Snapshot(pullRequests: [makePR(lastCommentId: "c1")])
        let events = engine.events(previous: .empty, current: current)
        XCTAssertTrue(events.isEmpty)
    }

    func testDetectsNewComment() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(lastCommentId: "c1")])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(lastCommentId: "c2")])
        let events = engine.events(previous: old, current: new)
        XCTAssertEqual(events.count, 1)
        guard case .newComment = events.first else { return XCTFail("expected newComment") }
    }

    func testDetectsCheckTransitioningToFailure() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(checks: [
            CheckSummary(name: "build", conclusion: .pending, url: nil)
        ])])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(checks: [
            CheckSummary(name: "build", conclusion: .failure, url: nil)
        ])])
        let events = engine.events(previous: old, current: new)
        XCTAssertEqual(events.count, 1)
        guard case let .ciFailed(_, _, _, check) = events.first else { return XCTFail("expected ciFailed") }
        XCTAssertEqual(check, "build")
    }

    func testDoesNotDuplicateExistingFailure() {
        let failing = [CheckSummary(name: "build", conclusion: .failure, url: nil)]
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(checks: failing)])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(checks: failing)])
        XCTAssertTrue(engine.events(previous: old, current: new).isEmpty)
    }

    func testDetectsReviewRequested() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(category: .mine)])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(category: .reviewRequested)])
        let events = engine.events(previous: old, current: new)
        XCTAssertTrue(events.contains { if case .reviewRequested = $0 { return true } else { return false } })
    }

    func testDetectsMerged() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(isMerged: false)])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(isMerged: true)])
        let events = engine.events(previous: old, current: new)
        XCTAssertTrue(events.contains { if case .prMerged = $0 { return true } else { return false } })
    }

    func testPostMergeCIFailureIsDistinctEvent() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(isMerged: true, checks: [])
            .copyWith(isMerged: true, checks: [CheckSummary(name: "e2e", conclusion: .pending, url: nil)])])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(isMerged: true, checks: [])
            .copyWith(isMerged: true, checks: [CheckSummary(name: "e2e", conclusion: .failure, url: nil)])])
        let events = engine.events(previous: old, current: new)
        XCTAssertTrue(events.contains { if case .postMergeCIFailed = $0 { return true } else { return false } })
    }

    func testFilteringByMuteList() {
        let old = Snapshot(takenAt: Date(), pullRequests: [makePR(lastCommentId: "c1")])
        let new = Snapshot(takenAt: Date(), pullRequests: [makePR(lastCommentId: "c2")])
        let events = engine.events(previous: old, current: new)
        var settings = AppSettings.default
        settings.mutedPRIds = ["PR_1"]
        let filtered = events.filter { !settings.mutedPRIds.contains($0.prId) }
        XCTAssertTrue(filtered.isEmpty)
    }

    func testScopeMineOnlyExcludesReviewCategory() {
        var settings = AppSettings.default
        settings.scope = .mineOnly
        XCTAssertFalse(settings.allowsCategory(.reviewRequested))
        XCTAssertTrue(settings.allowsCategory(.mine))
    }
}

private extension PullRequest {
    func copyWith(isMerged: Bool, checks: [CheckSummary]) -> PullRequest {
        PullRequest(
            id: id, number: number, title: title, url: url, repository: repository,
            authorLogin: authorLogin, reviewers: reviewers, isDraft: isDraft,
            category: category,
            rollup: checks.contains(where: { $0.conclusion == .failure }) ? .failure : rollup,
            checks: checks, lastComment: lastComment, isMerged: isMerged,
            mergedAt: mergedAt, baseRef: baseRef
        )
    }
}

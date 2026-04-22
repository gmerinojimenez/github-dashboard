import Foundation

public protocol TokenProvider: Sendable {
    func token() throws -> String?
}

public actor GitHubClient: SnapshotSource {
    private let tokenProvider: TokenProvider
    private let session: URLSession
    private let decoder: JSONDecoder
    private let endpoint = URL(string: "https://api.github.com/graphql")!

    public init(tokenProvider: TokenProvider, session: URLSession = .shared) {
        self.tokenProvider = tokenProvider
        self.session = session
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func fetchSnapshot() async throws -> Snapshot {
        guard let token = try tokenProvider.token() else { throw GitHubClientError.notAuthenticated }
        let variables: [String: String] = [
            "mineSearch": "is:open is:pr author:@me archived:false",
            "reviewSearch": "is:open is:pr review-requested:@me archived:false",
            "mergedSearch": "is:merged is:pr author:@me archived:false",
            "reviewedByMeSearch": "is:pr reviewed-by:@me archived:false",
        ]
        let response: DashboardResponse = try await graphQL(
            query: Queries.dashboard, variables: variables, token: token
        )
        let mine = response.data.mine.nodes.map { $0.toModel(category: .mine) }
        let review = response.data.review.nodes.map { $0.toModel(category: .reviewRequested) }
        let merged = response.data.merged.nodes.map { $0.toModel(category: .recentlyMerged) }

        let viewerLogin = response.data.viewer.login
        let today = Calendar.current.startOfDay(for: Date())
        let reviewsDoneToday = response.data.reviewedByMe.nodes.filter { pr in
            (pr.reviews?.nodes ?? []).contains { review in
                review.author?.login == viewerLogin &&
                (review.state == "APPROVED" || review.state == "CHANGES_REQUESTED") &&
                Calendar.current.startOfDay(for: review.submittedAt) == today
            }
        }.count

        return Snapshot(takenAt: Date(), pullRequests: mine + review + merged, reviewsDoneToday: reviewsDoneToday)
    }

    private func graphQL<T: Decodable>(query: String, variables: [String: String], token: String) async throws -> T {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("github-dashboard/0.1", forHTTPHeaderField: "User-Agent")
        let body: [String: Any] = ["query": query, "variables": variables]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubClientError.http(-1, "No response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw GitHubClientError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw GitHubClientError.decoding(String(describing: error))
        }
    }
}

struct DashboardResponse: Decodable {
    struct Data: Decodable {
        let mine: Search
        let review: Search
        let merged: Search
        let reviewedByMe: ReviewedSearch
        let viewer: Viewer
    }
    struct Search: Decodable {
        let nodes: [PRNode]
    }
    struct ReviewedSearch: Decodable {
        let nodes: [ReviewedPRNode]
    }
    struct Viewer: Decodable {
        let login: String
    }
    let data: Data
}

struct ReviewedPRNode: Decodable {
    struct Reviews: Decodable {
        struct Node: Decodable {
            let state: String
            let submittedAt: Date
            let author: PRNode.Actor?
        }
        let nodes: [Node]
    }
    let id: String?
    let reviews: Reviews?
}

struct PRNode: Decodable {
    let id: String?
    let number: Int?
    let title: String?
    let url: String?
    let isDraft: Bool?
    let merged: Bool?
    let mergedAt: Date?
    let createdAt: Date?
    let baseRefName: String?
    let repository: Repo?
    let author: Actor?
    let reviewRequests: ReviewRequests?
    let comments: CommentsConnection?
    let commits: CommitsConnection?

    struct Repo: Decodable { let nameWithOwner: String }
    struct Actor: Decodable { let login: String? }
    struct ReviewRequests: Decodable {
        struct Node: Decodable {
            struct Reviewer: Decodable { let login: String?; let slug: String? }
            let requestedReviewer: Reviewer?
        }
        let nodes: [Node]
    }
    struct CommentsConnection: Decodable {
        struct Node: Decodable {
            let id: String
            let createdAt: Date
            let author: Actor?
        }
        let nodes: [Node]
    }
    struct CommitsConnection: Decodable {
        struct Node: Decodable {
            let commit: Commit
        }
        struct Commit: Decodable {
            let oid: String
            let statusCheckRollup: Rollup?
        }
        struct Rollup: Decodable {
            let state: String?
            let contexts: Contexts
        }
        struct Contexts: Decodable {
            let nodes: [Context]
        }
        struct Context: Decodable {
            let __typename: String
            let name: String?
            let conclusion: String?
            let status: String?
            let detailsUrl: String?
            let context: String?
            let state: String?
            let targetUrl: String?
        }
        let nodes: [Node]
    }

    func toModel(category: PRCategory) -> PullRequest {
        let rollupRaw = commits?.nodes.first?.commit.statusCheckRollup?.state
        let rollup = RollupState.parse(rollupRaw)
        let checks: [CheckSummary] = (commits?.nodes.first?.commit.statusCheckRollup?.contexts.nodes ?? []).map { ctx in
            let name = ctx.name ?? ctx.context ?? ctx.__typename
            let rawConclusion = ctx.conclusion ?? ctx.state ?? ctx.status
            return CheckSummary(
                name: name,
                conclusion: RollupState.parse(rawConclusion),
                url: ctx.detailsUrl ?? ctx.targetUrl
            )
        }
        let reviewers: [String] = (reviewRequests?.nodes ?? []).compactMap {
            $0.requestedReviewer?.login ?? $0.requestedReviewer?.slug
        }
        let lastComment = comments?.nodes.last.map {
            CommentSummary(id: $0.id, createdAt: $0.createdAt, authorLogin: $0.author?.login)
        }
        return PullRequest(
            id: id ?? UUID().uuidString,
            number: number ?? 0,
            title: title ?? "",
            url: url ?? "",
            repository: repository?.nameWithOwner ?? "",
            authorLogin: author?.login,
            reviewers: reviewers,
            isDraft: isDraft ?? false,
            category: category,
            rollup: rollup,
            checks: checks,
            lastComment: lastComment,
            isMerged: merged ?? false,
            mergedAt: mergedAt,
            createdAt: createdAt,
            baseRef: baseRefName
        )
    }
}

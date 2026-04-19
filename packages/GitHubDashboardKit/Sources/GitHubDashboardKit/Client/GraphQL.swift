import Foundation

public struct GraphQLRequest: Sendable {
    public let query: String
    public let variables: [String: String]

    public init(query: String, variables: [String: String] = [:]) {
        self.query = query
        self.variables = variables
    }
}

public enum GitHubClientError: Error, Sendable {
    case notAuthenticated
    case http(Int, String)
    case decoding(String)
}

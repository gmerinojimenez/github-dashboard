import Foundation

enum Queries {
    static let dashboard = """
    query Dashboard($mineSearch: String!, $reviewSearch: String!, $mergedSearch: String!, $reviewedByMeSearch: String!) {
      mine: search(query: $mineSearch, type: ISSUE, first: 50) {
        nodes { ...PRFields }
      }
      review: search(query: $reviewSearch, type: ISSUE, first: 50) {
        nodes { ...PRFields }
      }
      merged: search(query: $mergedSearch, type: ISSUE, first: 20) {
        nodes { ...PRFields }
      }
      reviewedByMe: search(query: $reviewedByMeSearch, type: ISSUE, first: 50) {
        nodes {
          ... on PullRequest {
            id
            reviews(last: 20) {
              nodes { state submittedAt author { login } }
            }
          }
        }
      }
      viewer { login }
    }

    fragment PRFields on PullRequest {
      id
      number
      title
      url
      isDraft
      merged
      mergedAt
      createdAt
      baseRefName
      repository { nameWithOwner }
      author { login }
      reviewRequests(first: 10) {
        nodes { requestedReviewer { __typename ... on User { login } ... on Team { slug } } }
      }
      comments(last: 1) {
        nodes { id createdAt author { login } }
      }
      commits(last: 1) {
        nodes {
          commit {
            oid
            statusCheckRollup {
              state
              contexts(first: 50) {
                nodes {
                  __typename
                  ... on CheckRun { name conclusion status detailsUrl }
                  ... on StatusContext { context state targetUrl }
                }
              }
            }
          }
        }
      }
    }
    """
}

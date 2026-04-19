import Foundation
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
#if os(macOS)
import AppKit
#endif

public struct OAuthConfig: Sendable {
    public let redirectURI: String
    public let scopes: [String]

    public init(
        redirectURI: String = "githubdashboard://oauth-callback",
        scopes: [String] = ["repo", "read:org", "notifications"]
    ) {
        self.redirectURI = redirectURI
        self.scopes = scopes
    }
}

public enum OAuthError: Error, Sendable {
    case missingCode
    case invalidCallback
    case tokenExchangeFailed(Int)
    case cancelled
    case platformUnavailable
    case missingClientId
}

public protocol TokenStore: TokenProvider {
    func setToken(_ token: String) throws
    func clear() throws
}

#if canImport(Security)
extension Keychain: TokenStore {
    public func setToken(_ token: String) throws { try set(token) }
    public func token() throws -> String? { try get() }
    public func clear() throws { try remove() }
}
#endif

#if canImport(AuthenticationServices) && (os(macOS) || os(iOS))
@MainActor
public final class OAuthCoordinator: NSObject, ASWebAuthenticationPresentationContextProviding {
    private let config: OAuthConfig
    private let store: TokenStore
    private let session: URLSession

    public init(config: OAuthConfig = OAuthConfig(), store: TokenStore, session: URLSession = .shared) {
        self.config = config
        self.store = store
        self.session = session
    }

    public func connect(clientId: String) async throws {
        let trimmed = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw OAuthError.missingClientId }
        let pkce = PKCE()
        let state = UUID().uuidString
        let authURL = buildAuthorizeURL(clientId: trimmed, pkce: pkce, state: state)
        let code = try await performAuthSession(url: authURL, state: state)
        let token = try await exchangeCode(code, clientId: trimmed, verifier: pkce.verifier)
        try store.setToken(token)
    }

    public func signOut() throws {
        try store.clear()
    }

    public func currentToken() throws -> String? {
        try store.token()
    }

    private func buildAuthorizeURL(clientId: String, pkce: PKCE, state: String) -> URL {
        var comps = URLComponents(string: "https://github.com/login/oauth/authorize")!
        comps.queryItems = [
            .init(name: "client_id", value: clientId),
            .init(name: "redirect_uri", value: config.redirectURI),
            .init(name: "scope", value: config.scopes.joined(separator: " ")),
            .init(name: "state", value: state),
            .init(name: "code_challenge", value: pkce.challenge),
            .init(name: "code_challenge_method", value: pkce.method),
        ]
        return comps.url!
    }

    private func performAuthSession(url: URL, state: String) async throws -> String {
        let scheme = URL(string: config.redirectURI)?.scheme ?? "githubdashboard"
        return try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { callback, error in
                if let error {
                    let nsError = error as NSError
                    if nsError.domain == ASWebAuthenticationSessionError.errorDomain,
                       nsError.code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                        continuation.resume(throwing: OAuthError.cancelled)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                guard let callback,
                      let comps = URLComponents(url: callback, resolvingAgainstBaseURL: false),
                      let code = comps.queryItems?.first(where: { $0.name == "code" })?.value,
                      comps.queryItems?.first(where: { $0.name == "state" })?.value == state
                else {
                    continuation.resume(throwing: OAuthError.invalidCallback)
                    return
                }
                continuation.resume(returning: code)
            }
            session.prefersEphemeralWebBrowserSession = false
            session.presentationContextProvider = self
            if !session.start() {
                continuation.resume(throwing: OAuthError.platformUnavailable)
            }
        }
    }

    private func exchangeCode(_ code: String, clientId: String, verifier: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://github.com/login/oauth/access_token")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var comps = URLComponents()
        comps.queryItems = [
            .init(name: "client_id", value: clientId),
            .init(name: "code", value: code),
            .init(name: "redirect_uri", value: config.redirectURI),
            .init(name: "code_verifier", value: verifier),
        ]
        request.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OAuthError.tokenExchangeFailed((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        struct TokenResponse: Decodable { let access_token: String }
        return try JSONDecoder().decode(TokenResponse.self, from: data).access_token
    }

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if os(macOS)
        return NSApplication.shared.keyWindow ?? ASPresentationAnchor()
        #else
        return ASPresentationAnchor()
        #endif
    }
}

#endif

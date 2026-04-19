import Foundation
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

public struct OAuthConfig: Sendable {
    public let scopes: [String]

    public init(scopes: [String] = ["repo", "read:org", "notifications"]) {
        self.scopes = scopes
    }
}

public enum OAuthError: Error, Sendable, LocalizedError {
    case missingClientId
    case httpError(Int, String)
    case decodingError(String)
    case accessDenied
    case expiredToken
    case unsupportedGrantType
    case deviceFlowDisabled

    public var errorDescription: String? {
        switch self {
        case .missingClientId: return "Client ID is empty. Paste it in Settings → Account."
        case let .httpError(code, body): return "HTTP \(code): \(body)"
        case let .decodingError(msg): return "Decoding error: \(msg)"
        case .accessDenied: return "Authorization denied."
        case .expiredToken: return "Code expired before it was used. Try again."
        case .unsupportedGrantType: return "GitHub rejected the device flow. Enable 'Device Flow' in your OAuth App settings."
        case .deviceFlowDisabled: return "This OAuth App does not have Device Flow enabled."
        }
    }
}

public struct DeviceFlowChallenge: Sendable, Equatable {
    public let deviceCode: String
    public let userCode: String
    public let verificationURI: URL
    public let interval: Int
    public let expiresIn: Int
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

@MainActor
public final class OAuthCoordinator {
    private let config: OAuthConfig
    private let store: TokenStore
    private let session: URLSession

    public init(config: OAuthConfig = OAuthConfig(), store: TokenStore, session: URLSession = .shared) {
        self.config = config
        self.store = store
        self.session = session
    }

    public func signOut() throws { try store.clear() }
    public func currentToken() throws -> String? { try store.token() }

    public func startDeviceFlow(clientId: String) async throws -> DeviceFlowChallenge {
        let trimmed = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw OAuthError.missingClientId }

        var request = URLRequest(url: URL(string: "https://github.com/login/device/code")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var comps = URLComponents()
        comps.queryItems = [
            .init(name: "client_id", value: trimmed),
            .init(name: "scope", value: config.scopes.joined(separator: " ")),
        ]
        request.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OAuthError.httpError(
                (response as? HTTPURLResponse)?.statusCode ?? -1,
                String(data: data, encoding: .utf8) ?? ""
            )
        }

        struct Response: Decodable {
            let deviceCode: String
            let userCode: String
            let verificationUri: String
            let interval: Int
            let expiresIn: Int
            enum CodingKeys: String, CodingKey {
                case deviceCode = "device_code"
                case userCode = "user_code"
                case verificationUri = "verification_uri"
                case interval
                case expiresIn = "expires_in"
            }
        }
        struct ErrorResponse: Decodable { let error: String }

        if let err = try? JSONDecoder().decode(ErrorResponse.self, from: data), err.error == "device_flow_disabled" {
            throw OAuthError.deviceFlowDisabled
        }

        let decoded: Response
        do { decoded = try JSONDecoder().decode(Response.self, from: data) }
        catch { throw OAuthError.decodingError(String(describing: error)) }

        guard let url = URL(string: decoded.verificationUri) else {
            throw OAuthError.decodingError("invalid verification_uri")
        }

        return DeviceFlowChallenge(
            deviceCode: decoded.deviceCode,
            userCode: decoded.userCode,
            verificationURI: url,
            interval: max(1, decoded.interval),
            expiresIn: decoded.expiresIn
        )
    }

    public func pollForToken(challenge: DeviceFlowChallenge, clientId: String) async throws -> String {
        let trimmed = clientId.trimmingCharacters(in: .whitespacesAndNewlines)
        var interval = challenge.interval
        let deadline = Date().addingTimeInterval(TimeInterval(challenge.expiresIn))

        while Date() < deadline {
            try await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
            let outcome = try await requestToken(clientId: trimmed, deviceCode: challenge.deviceCode)
            switch outcome {
            case let .success(token):
                try store.setToken(token)
                return token
            case .pending:
                continue
            case .slowDown:
                interval += 5
            case .accessDenied:
                throw OAuthError.accessDenied
            case .expired:
                throw OAuthError.expiredToken
            case .unsupportedGrantType:
                throw OAuthError.unsupportedGrantType
            }
        }
        throw OAuthError.expiredToken
    }

    public func openVerificationURL(_ challenge: DeviceFlowChallenge) {
        #if os(macOS)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(challenge.userCode, forType: .string)
        NSWorkspace.shared.open(challenge.verificationURI)
        #elseif canImport(UIKit)
        UIPasteboard.general.string = challenge.userCode
        UIApplication.shared.open(challenge.verificationURI)
        #endif
    }

    private enum PollOutcome {
        case success(String)
        case pending
        case slowDown
        case accessDenied
        case expired
        case unsupportedGrantType
    }

    private func requestToken(clientId: String, deviceCode: String) async throws -> PollOutcome {
        var request = URLRequest(url: URL(string: "https://github.com/login/oauth/access_token")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var comps = URLComponents()
        comps.queryItems = [
            .init(name: "client_id", value: clientId),
            .init(name: "device_code", value: deviceCode),
            .init(name: "grant_type", value: "urn:ietf:params:oauth:grant-type:device_code"),
        ]
        request.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OAuthError.httpError(
                (response as? HTTPURLResponse)?.statusCode ?? -1,
                String(data: data, encoding: .utf8) ?? ""
            )
        }

        struct TokenResponse: Decodable { let access_token: String? ; let error: String? }
        let decoded: TokenResponse
        do { decoded = try JSONDecoder().decode(TokenResponse.self, from: data) }
        catch { throw OAuthError.decodingError(String(describing: error)) }

        if let token = decoded.access_token { return .success(token) }
        switch decoded.error {
        case "authorization_pending": return .pending
        case "slow_down": return .slowDown
        case "access_denied": return .accessDenied
        case "expired_token": return .expired
        case "unsupported_grant_type": return .unsupportedGrantType
        default:
            throw OAuthError.httpError(200, String(data: data, encoding: .utf8) ?? "")
        }
    }
}

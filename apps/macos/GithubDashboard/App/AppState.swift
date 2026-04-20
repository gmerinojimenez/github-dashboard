import Foundation
import Observation
import GitHubDashboardKit

@MainActor
@Observable
final class AppState {
    var snapshot: Snapshot = .empty
    var settings: AppSettings = .default
    var isAuthenticated: Bool = false
    var isRefreshing: Bool = false
    var lastError: String?
    var pendingChallenge: DeviceFlowChallenge?
    var isConnecting: Bool = false
    /// Set to true when the user initiated connection from the menu bar so the
    /// Settings scene picks it up on first appearance and auto-triggers the flow.
    var shouldAutoConnect: Bool = false

    private let storage: StorageProtocol
    private let client: GitHubClient
    private let oauth: OAuthCoordinator
    private let keychain = Keychain()
    private let engine: PollingEngine
    private let presenter: UserNotificationPresenter

    init() {
        let storage = try! FileStorage()
        self.storage = storage
        let kc = Keychain()
        self.client = GitHubClient(tokenProvider: kc)
        self.oauth = OAuthCoordinator(store: kc)
        self.presenter = UserNotificationPresenter()
        self.engine = PollingEngine(
            source: client,
            storage: storage,
            sink: NotificationsEngine(presenter: presenter)
        )
    }

    func bootstrap() async {
        await presenter.requestAuthorization()
        var loaded = (try? await storage.loadSettings()) ?? .default
        // Always force the bundled client id (it's public and ships with the app).
        if loaded.oauthClientId != AppConstants.githubClientId {
            loaded.oauthClientId = AppConstants.githubClientId
            try? await storage.saveSettings(loaded)
        }
        self.settings = loaded
        await engine.updateSettings(loaded)
        if let cached = try? await storage.loadSnapshot() {
            self.snapshot = cached
        }
        isAuthenticated = (try? keychain.get()) != nil
        if isAuthenticated {
            await refresh()
            await engine.start()
        }
    }

    func connect() async {
        guard !isConnecting else { return }
        isConnecting = true
        lastError = nil
        defer { isConnecting = false; pendingChallenge = nil }
        do {
            let challenge = try await oauth.startDeviceFlow(clientId: settings.oauthClientId)
            pendingChallenge = challenge
            oauth.openVerificationURL(challenge)
            _ = try await oauth.pollForToken(challenge: challenge, clientId: settings.oauthClientId)
            isAuthenticated = true
            await refresh()
            await engine.start()
        } catch {
            lastError = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
        }
    }

    func cancelConnect() {
        pendingChallenge = nil
        isConnecting = false
    }

    func signOut() async {
        try? oauth.signOut()
        await engine.stop()
        isAuthenticated = false
        snapshot = .empty
    }

    func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let snapshot = try await client.fetchSnapshot()
            self.snapshot = snapshot
            try? await storage.saveSnapshot(snapshot)
        } catch {
            lastError = String(describing: error)
        }
    }

    func toggleMute(_ pr: PullRequest) async {
        if settings.mutedPRIds.contains(pr.id) {
            settings.mutedPRIds.remove(pr.id)
        } else {
            settings.mutedPRIds.insert(pr.id)
        }
        await persistSettings()
    }

    func updateSettings(_ transform: (inout AppSettings) -> Void) async {
        var s = settings
        transform(&s)
        settings = s
        await persistSettings()
    }

    private func persistSettings() async {
        try? await storage.saveSettings(settings)
        await engine.updateSettings(settings)
    }
}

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
        self.oauth = OAuthCoordinator(
            config: OAuthConfig(clientId: Self.clientIdFromBundle()),
            store: kc
        )
        self.presenter = UserNotificationPresenter()
        let engine = PollingEngine(
            source: client,
            storage: storage,
            sink: NotificationsEngine(presenter: presenter),
            settingsProvider: { [weak self] in
                self?.settings ?? .default
            }
        )
        self.engine = engine
    }

    func bootstrap() async {
        await presenter.requestAuthorization()
        self.settings = (try? await storage.loadSettings()) ?? .default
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
        do {
            try await oauth.connect()
            isAuthenticated = true
            await refresh()
            await engine.start()
        } catch {
            lastError = String(describing: error)
        }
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
    }

    private static func clientIdFromBundle() -> String {
        (Bundle.main.object(forInfoDictionaryKey: "GitHubOAuthClientId") as? String) ?? ""
    }
}

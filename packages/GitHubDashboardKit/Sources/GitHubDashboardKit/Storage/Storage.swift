import Foundation

public protocol StorageProtocol: Sendable {
    func loadSnapshot() async throws -> Snapshot?
    func saveSnapshot(_ snapshot: Snapshot) async throws
    func loadSettings() async throws -> AppSettings
    func saveSettings(_ settings: AppSettings) async throws
}

public actor FileStorage: StorageProtocol {
    private let snapshotURL: URL
    private let settingsURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(directory: URL? = nil) throws {
        let base: URL
        if let directory {
            base = directory
        } else {
            let appSupport = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
            )
            base = appSupport.appendingPathComponent("GithubDashboard", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.snapshotURL = base.appendingPathComponent("snapshot.json")
        self.settingsURL = base.appendingPathComponent("settings.json")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func loadSnapshot() async throws -> Snapshot? {
        guard FileManager.default.fileExists(atPath: snapshotURL.path) else { return nil }
        let data = try Data(contentsOf: snapshotURL)
        return try decoder.decode(Snapshot.self, from: data)
    }

    public func saveSnapshot(_ snapshot: Snapshot) async throws {
        let data = try encoder.encode(snapshot)
        try data.write(to: snapshotURL, options: .atomic)
    }

    public func loadSettings() async throws -> AppSettings {
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return .default }
        let data = try Data(contentsOf: settingsURL)
        return try decoder.decode(AppSettings.self, from: data)
    }

    public func saveSettings(_ settings: AppSettings) async throws {
        let data = try encoder.encode(settings)
        try data.write(to: settingsURL, options: .atomic)
    }
}

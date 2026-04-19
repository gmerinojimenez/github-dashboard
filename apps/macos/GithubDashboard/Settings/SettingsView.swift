import SwiftUI
import GitHubDashboardKit

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        TabView {
            accountTab.tabItem { Label("Account", systemImage: "person.crop.circle") }
            notificationsTab.tabItem { Label("Notifications", systemImage: "bell") }
            mutedTab.tabItem { Label("Muted PRs", systemImage: "bell.slash") }
        }
        .frame(width: 520, height: 420)
        .padding()
    }

    private var accountTab: some View {
        Form {
            Section("GitHub OAuth App") {
                TextField("Client ID", text: clientIdBinding)
                    .textFieldStyle(.roundedBorder)
                    .disableAutocorrection(true)
                Text("Create a GitHub OAuth App, enable Device Flow in its settings, then paste the Client ID here.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                if state.isAuthenticated {
                    Text("Connected to GitHub.")
                    Button("Sign out") {
                        Task { await state.signOut() }
                    }
                } else if let challenge = state.pendingChallenge {
                    deviceCodePanel(challenge: challenge)
                } else {
                    Button(state.isConnecting ? "Connecting…" : "Connect with GitHub") {
                        Task { await state.connect() }
                    }
                    .disabled(
                        state.isConnecting ||
                        state.settings.oauthClientId.trimmingCharacters(in: .whitespaces).isEmpty
                    )
                }
            }
            if let err = state.lastError {
                Text(err).font(.caption).foregroundStyle(.red).textSelection(.enabled)
            }
        }
    }

    private func deviceCodePanel(challenge: DeviceFlowChallenge) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Enter this code on github.com:").font(.caption).foregroundStyle(.secondary)
            HStack {
                Text(challenge.userCode)
                    .font(.system(.title2, design: .monospaced).weight(.bold))
                    .textSelection(.enabled)
                Spacer()
                Button("Copy") {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(challenge.userCode, forType: .string)
                }
            }
            HStack {
                Link("Open \(challenge.verificationURI.host ?? "github.com")", destination: challenge.verificationURI)
                Spacer()
                Button("Cancel", role: .cancel) { state.cancelConnect() }
            }
            Text("The code was also copied to your clipboard. Waiting for authorization…")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
    }

    private var clientIdBinding: Binding<String> {
        Binding(
            get: { state.settings.oauthClientId },
            set: { new in Task { await state.updateSettings { $0.oauthClientId = new } } }
        )
    }

    private var notificationsTab: some View {
        Form {
            Picker("Scope", selection: scopeBinding) {
                Text("None").tag(NotificationScope.none)
                Text("Only mine").tag(NotificationScope.mineOnly)
                Text("Only review").tag(NotificationScope.reviewOnly)
                Text("Both").tag(NotificationScope.both)
            }
            Section("Events") {
                ForEach(EventKind.allCases, id: \.self) { kind in
                    Toggle(kindLabel(kind), isOn: kindBinding(kind))
                }
            }
            Picker("Polling interval", selection: intervalBinding) {
                Text("1 minute").tag(60)
                Text("3 minutes").tag(180)
                Text("5 minutes").tag(300)
                Text("10 minutes").tag(600)
            }
        }
    }

    private var mutedTab: some View {
        let muted = state.snapshot.pullRequests.filter { state.settings.mutedPRIds.contains($0.id) }
        return List {
            if muted.isEmpty {
                Text("No muted PRs.").foregroundStyle(.secondary)
            } else {
                ForEach(muted) { pr in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(pr.title).lineLimit(1)
                            Text("\(pr.repository) #\(pr.number)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Unmute") { Task { await state.toggleMute(pr) } }
                    }
                }
            }
        }
    }

    private var scopeBinding: Binding<NotificationScope> {
        Binding(
            get: { state.settings.scope },
            set: { new in Task { await state.updateSettings { $0.scope = new } } }
        )
    }

    private func kindBinding(_ kind: EventKind) -> Binding<Bool> {
        Binding(
            get: { state.settings.enabledKinds.contains(kind) },
            set: { enabled in
                Task {
                    await state.updateSettings {
                        if enabled { $0.enabledKinds.insert(kind) } else { $0.enabledKinds.remove(kind) }
                    }
                }
            }
        )
    }

    private var intervalBinding: Binding<Int> {
        Binding(
            get: { state.settings.pollingIntervalSeconds },
            set: { new in Task { await state.updateSettings { $0.pollingIntervalSeconds = new } } }
        )
    }

    private func kindLabel(_ kind: EventKind) -> String {
        switch kind {
        case .comment: return "New comments"
        case .ciFailed: return "Failed CI jobs"
        case .reviewRequested: return "Review requested"
        case .merged: return "PR merged"
        case .postMergeCIFailed: return "Post-merge CI failures"
        }
    }
}

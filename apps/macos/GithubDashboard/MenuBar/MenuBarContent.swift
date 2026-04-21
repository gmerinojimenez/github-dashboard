import SwiftUI
import GitHubDashboardKit

struct MenuBarLabel: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let failing = state.snapshot.pullRequests.filter { $0.rollup == .failure }.count
        HStack(spacing: 4) {
            Image(systemName: failing > 0 ? "exclamationmark.octagon.fill" : "checkmark.seal")
            if failing > 0 { Text("\(failing)") }
        }
    }
}

struct MenuBarContent: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !state.isAuthenticated {
                Text("Not connected to GitHub")
                    .font(.headline)
                if state.isConnecting, let challenge = state.pendingChallenge {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Enter this code on github.com:")
                            .font(.caption).foregroundStyle(.secondary)
                        Text(challenge.userCode)
                            .font(.system(.title3, design: .monospaced).weight(.bold))
                            .textSelection(.enabled)
                        Text("(copied to clipboard, browser opened)")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                } else if state.isConnecting {
                    HStack { ProgressView().controlSize(.small); Text("Connecting…") }
                } else {
                    // SettingsLink reliably opens the Settings scene from a MenuBarExtra
                    // popover (plain Button + openSettings() doesn't). When the Settings
                    // view appears with this flag set, it auto-starts the device flow.
                    SettingsLink {
                        Text("Connect…")
                    }
                    .simultaneousGesture(TapGesture().onEnded {
                        state.shouldAutoConnect = true
                    })
                }
                if let err = state.lastError {
                    Text(err)
                        .font(.caption).foregroundStyle(.red)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                header
                Divider()
                summaryRow(label: "Open (mine)", count: count(.mine))
                summaryRow(label: "Review requested", count: count(.reviewRequested))
                summaryRow(label: "Failing CI", count: failingCount, color: .red)
                Divider()
                Button("Open dashboard") {
                    openWindow(id: "dashboard")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button(state.isRefreshing ? "Refreshing…" : "Refresh now") {
                    Task { await state.refresh() }
                }
                .disabled(state.isRefreshing)
            }
            Divider()
            SettingsLink {
                Text("Settings…")
            }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .padding(12)
    }

    private var header: some View {
        HStack {
            Image(systemName: "chart.bar.doc.horizontal")
            Text("GitHub Dashboard").font(.headline)
            Spacer()
        }
    }

    private func count(_ category: PRCategory) -> Int {
        state.snapshot.pullRequests.filter { $0.category == category }.count
    }

    private var failingCount: Int {
        state.snapshot.pullRequests.filter { $0.rollup == .failure }.count
    }

    private func summaryRow(label: String, count: Int, color: Color = .primary) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text("\(count)").foregroundStyle(color).monospacedDigit()
        }
    }
}

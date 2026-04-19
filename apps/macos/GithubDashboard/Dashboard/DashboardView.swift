import SwiftUI
import GitHubDashboardKit

struct DashboardView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        NavigationSplitView {
            List {
                Section("My Open PRs") {
                    ForEach(prs(for: .mine)) { pr in
                        NavigationLink(value: pr) { PRRowView(pr: pr) }
                    }
                }
                Section("Review Requested") {
                    ForEach(prs(for: .reviewRequested)) { pr in
                        NavigationLink(value: pr) { PRRowView(pr: pr) }
                    }
                }
                Section("Recently Merged (mine)") {
                    ForEach(prs(for: .recentlyMerged)) { pr in
                        NavigationLink(value: pr) { PRRowView(pr: pr) }
                    }
                }
            }
            .navigationDestination(for: PullRequest.self) { pr in
                PRDetailView(pr: pr)
            }
            .listStyle(.sidebar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { Task { await state.refresh() } } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .disabled(state.isRefreshing)
                }
            }
            .overlay {
                if !state.isAuthenticated {
                    emptyState
                } else if state.snapshot.pullRequests.isEmpty && state.isRefreshing {
                    ProgressView()
                }
            }
        } detail: {
            Text("Select a pull request").foregroundStyle(.secondary)
        }
    }

    private func prs(for category: PRCategory) -> [PullRequest] {
        state.snapshot.pullRequests
            .filter { $0.category == category }
            .sorted { $0.repository < $1.repository || ($0.repository == $1.repository && $0.number > $1.number) }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Connect your GitHub account in Settings to get started.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Connect…") { Task { await state.connect() } }
        }
        .padding()
    }
}

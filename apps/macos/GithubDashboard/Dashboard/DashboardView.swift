import SwiftUI
import GitHubDashboardKit

struct DashboardView: View {
    @Environment(AppState.self) private var state
    @State private var selectedPR: PullRequest?
    @State private var selectedDeploy: PullRequest?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Sidebar()
                    VBorder()
                    VStack(spacing: 0) {
                        StatsBar(
                            myPRCount: myPRs.count,
                            prSparkline: prSparkline,
                            deploySparkline: deploySparkline,
                            successDeployCount: deploys.filter { $0.rollup == .success }.count,
                            totalDeployCount: deploys.count,
                            reviewsDoneToday: state.snapshot.reviewsDoneToday
                        )
                        mainContent
                    }
                }
                StatusBar(
                    openCount: myPRs.count,
                    deployCount: deploys.count,
                    reviewCount: reviews.count,
                    lastSync: state.snapshot.takenAt,
                    isRefreshing: state.isRefreshing,
                    onRefresh: { Task { await state.refresh() } }
                )
            }

            if !state.isAuthenticated {
                emptyState
            } else if state.snapshot.pullRequests.isEmpty && state.isRefreshing {
                ProgressView().controlSize(.small).tint(Theme.text)
            }

            if let pr = selectedPR {
                PRDetailDialog(pr: pr, onClose: { selectedPR = nil })
                    .transition(.opacity)
                    .zIndex(1)
            }

            if let pr = selectedDeploy {
                DeployDetailDialog(pr: pr, onClose: { selectedDeploy = nil })
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeOut(duration: 0.12), value: selectedPR)
        .animation(.easeOut(duration: 0.12), value: selectedDeploy)
    }

    @ViewBuilder
    private var mainContent: some View {
        HSplitView {
            column(
                title: "MY PULL REQUESTS",
                accent: Theme.blue,
                count: myPRs.count,
                emptyText: "No open PRs."
            ) {
                ForEach(myPRs) { pr in
                    PRCard(pr: pr, onClick: { selectedPR = pr })
                }
            }

            column(
                title: "DEPLOYMENTS",
                accent: Theme.orange,
                count: deploys.count,
                emptyText: "No recent merges."
            ) {
                ForEach(deploys) { pr in
                    DeployCard(pr: pr, onClick: { selectedDeploy = pr })
                }
            }

            reviewColumn
        }
    }

    @ViewBuilder
    private func column<Content: View>(
        title: String,
        accent: Color,
        count: Int,
        emptyText: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            ColumnHeader(title: title, accent: accent, count: count)
            ScrollView {
                if count == 0 {
                    Text(emptyText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 8) {
                        content()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var reviewColumn: some View {
        VStack(spacing: 0) {
            ColumnHeader(title: "TO REVIEW", accent: Theme.textMuted, count: reviews.count)
            ScrollView {
                if reviews.isEmpty {
                    Text("Nothing awaiting your review.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(reviews) { pr in
                            ReviewRow(pr: pr, onClick: { selectedPR = pr })
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var myPRs: [PullRequest] {
        state.snapshot.pullRequests
            .filter { $0.category == .mine }
            .sorted(by: prSort)
    }

    private var deploys: [PullRequest] {
        state.snapshot.pullRequests
            .filter { $0.category == .recentlyMerged }
            .sorted { (a, b) in (a.mergedAt ?? .distantPast) > (b.mergedAt ?? .distantPast) }
    }

    private var reviews: [PullRequest] {
        state.snapshot.pullRequests
            .filter { $0.category == .reviewRequested }
            .sorted(by: prSort)
    }

    private func prSort(_ a: PullRequest, _ b: PullRequest) -> Bool {
        if a.repository != b.repository { return a.repository < b.repository }
        return a.number > b.number
    }

    /// Returns an array of 7 Doubles (oldest day first) counting how many
    /// of the given dates fall on each of the last 7 calendar days.
    private func dailyCounts(from dates: [Date], days: Int = 7) -> [Double] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<days).reversed().map { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { return 0 }
            return Double(dates.filter { cal.startOfDay(for: $0) == day }.count)
        }
    }

    private var prSparkline: [Double] {
        dailyCounts(from: myPRs.compactMap(\.createdAt))
    }

    private var deploySparkline: [Double] {
        dailyCounts(from: deploys.filter { $0.rollup == .success }.compactMap(\.mergedAt))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(Theme.textMuted)

            if let challenge = state.pendingChallenge {
                VStack(spacing: 8) {
                    Text("Enter this code on github.com:")
                        .foregroundStyle(Theme.textMuted)
                    Text(challenge.userCode)
                        .font(.system(.title, design: .monospaced).weight(.bold))
                        .textSelection(.enabled)
                        .foregroundStyle(Theme.text)
                    Text("(copied to clipboard, browser opened)")
                        .font(.caption)
                        .foregroundStyle(Theme.textFaint)
                    Button("Cancel") { state.cancelConnect() }
                }
            } else if state.isConnecting {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Connecting…").foregroundStyle(Theme.textMuted)
                }
            } else {
                Text("Connect your GitHub account to get started.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.textMuted)
                Button("Connect with GitHub") { Task { await state.connect() } }
                    .buttonStyle(.borderedProminent)
            }

            if let err = state.lastError {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(Theme.red)
                    .textSelection(.enabled)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
    }
}

private struct Sidebar: View {
    var body: some View {
        VStack(spacing: 10) {
            SidebarIconLabel(icon: "square.grid.2x2", isActive: true)
                .help("Dashboard")
            SettingsLink {
                SidebarIconLabel(icon: "gearshape", isActive: false)
            }
            .buttonStyle(.plain)
            .help("Settings")
            Spacer()
        }
        .padding(.vertical, 12)
        .frame(width: 52)
        .frame(maxHeight: .infinity)
        .background(Theme.bgSection)
    }
}

private struct SidebarIconLabel: View {
    let icon: String
    let isActive: Bool

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 16))
            .foregroundStyle(isActive ? Theme.text : Theme.textMuted)
            .frame(width: 36, height: 36)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isActive ? Color.white.opacity(0.1) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isActive ? Theme.borderStrong : .clear, lineWidth: 1)
            )
    }
}

private struct StatusBar: View {
    let openCount: Int
    let deployCount: Int
    let reviewCount: Int
    let lastSync: Date
    let isRefreshing: Bool
    let onRefresh: () -> Void

    var body: some View {
        HStack {
            Text("\(openCount) PRs open · \(deployCount) merged · \(reviewCount) to review")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Theme.textFaint)
            Spacer()
            Button(action: onRefresh) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9, weight: .semibold))
                    Text("last sync: \(syncText)")
                        .font(.system(size: 10, design: .monospaced))
                }
                .foregroundStyle(Theme.textFaint)
            }
            .buttonStyle(.plain)
            .disabled(isRefreshing)
            .keyboardShortcut("r", modifiers: .command)
            .help("Refresh (⌘R)")
        }
        .padding(.horizontal, 14)
        .frame(height: 24)
        .frame(maxWidth: .infinity)
        .background(Theme.bgSection)
        .overlay(alignment: .top) { HBorder() }
    }

    private var syncText: String {
        if isRefreshing { return "refreshing…" }
        if lastSync == .distantPast { return "never" }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .short
        return fmt.localizedString(for: lastSync, relativeTo: Date())
    }
}

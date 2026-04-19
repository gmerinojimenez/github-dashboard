import SwiftUI
import GitHubDashboardKit

struct PRDetailView: View {
    @Environment(AppState.self) private var state
    let pr: PullRequest

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                Divider()
                checksSection
                if let last = pr.lastComment {
                    Divider()
                    commentSection(last)
                }
                if !pr.reviewers.isEmpty {
                    Divider()
                    reviewersSection
                }
            }
            .padding()
        }
        .navigationTitle("\(pr.repository) #\(pr.number)")
        .toolbar {
            ToolbarItem {
                Button {
                    Task { await state.toggleMute(pr) }
                } label: {
                    Label(
                        state.settings.mutedPRIds.contains(pr.id) ? "Unmute" : "Mute",
                        systemImage: state.settings.mutedPRIds.contains(pr.id) ? "bell.slash.fill" : "bell"
                    )
                }
            }
            ToolbarItem {
                Link(destination: URL(string: pr.url) ?? URL(string: "https://github.com")!) {
                    Label("Open in GitHub", systemImage: "arrow.up.forward.square")
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(pr.title).font(.title2).bold()
            HStack {
                if let author = pr.authorLogin { Text("by @\(author)").foregroundStyle(.secondary) }
                if pr.isMerged { Label("merged", systemImage: "arrow.triangle.merge").foregroundStyle(.purple) }
                if pr.isDraft { Label("draft", systemImage: "pencil").foregroundStyle(.secondary) }
            }
            .font(.caption)
        }
    }

    private var checksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Checks").font(.headline)
            if pr.checks.isEmpty {
                Text("No checks reported.").foregroundStyle(.secondary)
            } else {
                ForEach(pr.checks) { check in
                    HStack {
                        stateIcon(check.conclusion)
                        Text(check.name)
                        Spacer()
                        if let urlString = check.url, let url = URL(string: urlString) {
                            Link("logs", destination: url).font(.caption)
                        }
                    }
                }
            }
        }
    }

    private func commentSection(_ comment: CommentSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Last comment").font(.headline)
            Text("\(comment.authorLogin ?? "unknown") · \(comment.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .foregroundStyle(.secondary).font(.caption)
        }
    }

    private var reviewersSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Reviewers").font(.headline)
            Text(pr.reviewers.map { "@\($0)" }.joined(separator: ", "))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func stateIcon(_ state: RollupState) -> some View {
        switch state {
        case .success: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failure, .error: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        case .pending, .expected: Image(systemName: "clock.fill").foregroundStyle(.yellow)
        case .unknown: Image(systemName: "questionmark.circle").foregroundStyle(.secondary)
        }
    }
}

import SwiftUI
import GitHubDashboardKit

struct PRRowView: View {
    @Environment(AppState.self) private var state
    let pr: PullRequest

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            rollupIcon
            VStack(alignment: .leading, spacing: 2) {
                Text(pr.title).lineLimit(1).font(.body)
                HStack(spacing: 6) {
                    Text(pr.repository).font(.caption).foregroundStyle(.secondary)
                    Text("#\(pr.number)").font(.caption).foregroundStyle(.secondary)
                    if pr.isDraft { Tag(text: "draft") }
                    if pr.isMerged { Tag(text: "merged", color: .purple) }
                }
            }
            Spacer(minLength: 4)
            Button {
                Task { await state.toggleMute(pr) }
            } label: {
                Image(systemName: state.settings.mutedPRIds.contains(pr.id) ? "bell.slash.fill" : "bell")
            }
            .buttonStyle(.borderless)
            .help(state.settings.mutedPRIds.contains(pr.id) ? "Unmute" : "Mute")
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var rollupIcon: some View {
        switch pr.rollup {
        case .success:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failure, .error:
            Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        case .pending, .expected:
            Image(systemName: "clock.fill").foregroundStyle(.yellow)
        case .unknown:
            Image(systemName: "questionmark.circle").foregroundStyle(.secondary)
        }
    }
}

private struct Tag: View {
    let text: String
    var color: Color = .secondary
    var body: some View {
        Text(text)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

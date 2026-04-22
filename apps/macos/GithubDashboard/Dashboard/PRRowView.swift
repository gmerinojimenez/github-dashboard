import SwiftUI
import GitHubDashboardKit

struct PRCard: View {
    @Environment(AppState.self) private var state
    let pr: PullRequest
    let onClick: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    StatusDot(color: statusColor(for: pr.rollup))
                    Text(pr.title)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if state.settings.mutedPRIds.contains(pr.id) {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.textFaint)
                    }
                }
                HStack(spacing: 5) {
                    Text("\(pr.repository) #\(pr.number)")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                    if let pill = checksPill(for: pr.rollup) { pill }
                    if let lc = pr.lastComment, let author = lc.authorLogin {
                        Pill(text: "💬 @\(author)", color: Theme.blue)
                    }
                    if pr.isDraft {
                        Pill(text: "draft", color: Theme.textMuted)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.bgPanel)
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(hover ? Theme.borderStrong : Theme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .contentShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .contextMenu {
            Button(state.settings.mutedPRIds.contains(pr.id) ? "Unmute" : "Mute") {
                Task { await state.toggleMute(pr) }
            }
            if let url = URL(string: pr.url) {
                Link("Open in GitHub", destination: url)
            }
        }
    }
}

private func checksPill(for rollup: RollupState) -> Pill? {
    switch rollup {
    case .success:
        return Pill(text: "✓ checks", color: Theme.green)
    case .failure, .error:
        return Pill(text: "✗ checks", color: Theme.red)
    case .pending, .expected:
        return Pill(text: "… running", color: Theme.orange)
    case .unknown:
        return nil
    }
}

struct DeployCard: View {
    let pr: PullRequest
    let onClick: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    StatusDot(color: statusColor(for: pr.rollup))
                    Text(pr.title)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                }
                HStack(spacing: 5) {
                    if let base = pr.baseRef {
                        Pill(text: base, color: Theme.textFaint)
                    }
                    Pill(text: deployLabel, color: statusColor(for: pr.rollup))
                    Text(relativeMergedAt)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.bgPanel)
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(hover ? Theme.borderStrong : Theme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .contentShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .contextMenu {
            if let url = URL(string: pr.url) {
                Link("Open in GitHub", destination: url)
            }
        }
    }

    private var deployLabel: String {
        switch pr.rollup {
        case .success:            return "✓ deployed"
        case .failure, .error:    return "✗ failed"
        case .pending, .expected: return "… running"
        case .unknown:            return "— no checks"
        }
    }

    private var relativeMergedAt: String {
        guard let date = pr.mergedAt else { return "" }
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .short
        return fmt.localizedString(for: date, relativeTo: Date())
    }
}

struct ReviewRow: View {
    let pr: PullRequest
    let onClick: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: onClick) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    StatusDot(color: statusColor(for: pr.rollup))
                    Text(pr.title)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                }
                HStack(spacing: 5) {
                    if let author = pr.authorLogin {
                        Text("@\(author)")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Theme.textFaint)
                    }
                    Pill(text: pr.repository, color: Theme.textMuted)
                    if pr.lastComment != nil {
                        Pill(text: "💬", color: Theme.blue)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hover ? Color.white.opacity(0.03) : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.border).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

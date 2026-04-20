import SwiftUI
import GitHubDashboardKit

struct PRDetailDialog: View {
    @Environment(AppState.self) private var state
    let pr: PullRequest
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onClose() }

            VStack(spacing: 0) {
                header
                bodyContent
                footer
            }
            .frame(width: 420)
            .background(Theme.bgPanel)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Theme.borderStrong, lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.7), radius: 40, x: 0, y: 20)
        }
    }

    private var header: some View {
        HStack {
            StatusDot(color: statusColor(for: pr.rollup))
            Text(pr.title)
                .font(.system(size: 12, design: .monospaced).weight(.medium))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
            Spacer()
            Button(action: onClose) {
                Text("✕")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4).stroke(Theme.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Theme.bgSection)
        .overlay(alignment: .bottom) { HBorder() }
    }

    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            statusSection
            metaRow
            HBorder()
            if !pr.checks.isEmpty { checksSection; HBorder() }
            if let last = pr.lastComment { commentSection(last) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("Status")
            HStack(spacing: 6) {
                if let pill = statusPill { pill }
                if let lc = pr.lastComment, let author = lc.authorLogin {
                    Pill(text: "💬 @\(author)", color: Theme.blue)
                }
                if !pr.reviewers.isEmpty {
                    Pill(text: "\(pr.reviewers.count) reviewers", color: Theme.textMuted)
                }
                if pr.isDraft {
                    Pill(text: "draft", color: Theme.textMuted)
                }
            }
        }
    }

    private var statusPill: Pill? {
        switch pr.rollup {
        case .success:
            return Pill(text: "✓ \(pr.checks.count) checks passed", color: Theme.green)
        case .failure, .error:
            let failing = pr.checks.filter { $0.conclusion == .failure || $0.conclusion == .error }.count
            return Pill(text: "✗ \(failing) tests failed", color: Theme.red)
        case .pending, .expected:
            return Pill(text: "… tests running", color: Theme.orange)
        case .unknown:
            return nil
        }
    }

    private var metaRow: some View {
        HStack(alignment: .top, spacing: 24) {
            metaItem(label: "Repository", value: pr.repository)
            if let base = pr.baseRef {
                metaItem(label: "Base branch", value: "→ \(base)")
            }
            if let lc = pr.lastComment {
                metaItem(label: "Last activity", value: relative(lc.createdAt))
            } else if let m = pr.mergedAt {
                metaItem(label: "Merged", value: relative(m))
            }
        }
    }

    private func metaItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel(label)
            Text(value)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.textMuted)
        }
    }

    private var checksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("Checks")
            VStack(spacing: 4) {
                ForEach(pr.checks) { check in
                    HStack(spacing: 6) {
                        StatusDot(color: statusColor(for: check.conclusion), size: 6)
                        Text(check.name)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.textMuted)
                        Spacer()
                        if let s = check.url, let url = URL(string: s) {
                            Link("logs", destination: url)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(Theme.textFaint)
                        }
                    }
                }
            }
        }
    }

    private func commentSection(_ comment: CommentSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("Recent comment")
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("@\(comment.authorLogin ?? "unknown")")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.blue)
                    Spacer()
                    Text(relative(comment.createdAt))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.bgSection)
            .overlay(
                RoundedRectangle(cornerRadius: 5).stroke(Theme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button(action: {
                Task { await state.toggleMute(pr) }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: state.settings.mutedPRIds.contains(pr.id) ? "bell.slash.fill" : "bell")
                    Text(state.settings.mutedPRIds.contains(pr.id) ? "Unmute" : "Mute")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.textMuted)
                .padding(.vertical, 7)
                .padding(.horizontal, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 5).stroke(Theme.border, lineWidth: 1)
                )
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .buttonStyle(.plain)

            if let url = URL(string: pr.url) {
                Link(destination: url) {
                    Text("Open in GitHub ↗")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5).stroke(Theme.border, lineWidth: 1)
                        )
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .overlay(alignment: .top) { HBorder() }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, design: .monospaced))
            .foregroundStyle(Theme.textFaint)
            .tracking(1)
    }

    private func relative(_ date: Date) -> String {
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .short
        return fmt.localizedString(for: date, relativeTo: Date())
    }
}

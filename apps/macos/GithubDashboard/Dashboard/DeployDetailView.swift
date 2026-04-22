import SwiftUI
import GitHubDashboardKit

struct DeployDetailDialog: View {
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
            .frame(width: 460)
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
        HStack(spacing: 10) {
            StatusDot(color: statusColor(for: pr.rollup))
            VStack(alignment: .leading, spacing: 2) {
                Text(summaryTitle)
                    .font(.system(size: 12, design: .monospaced).weight(.medium))
                    .foregroundStyle(Theme.text)
                Text(summarySubtitle)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.textFaint)
            }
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
        ScrollView {
            VStack(spacing: 0) {
                if pr.checks.isEmpty {
                    Text("No checks reported for this PR.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else {
                    ForEach(Array(pr.checks.enumerated()), id: \.element.id) { idx, check in
                        checkRow(check)
                        if idx < pr.checks.count - 1 {
                            HBorder().padding(.leading, 36)
                        }
                    }
                }
            }
        }
        .frame(maxHeight: 360)
    }

    private func checkRow(_ check: CheckSummary) -> some View {
        HStack(spacing: 10) {
            StatusDot(color: statusColor(for: check.conclusion), size: 7)
                .frame(width: 16, alignment: .center)
            Text(check.name)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.textMuted)
                .lineLimit(1)
            Spacer()
            if let s = check.url, let url = URL(string: s) {
                Link("Details ↗", destination: url)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.blue)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    private var footer: some View {
        HStack {
            if let url = URL(string: pr.url) {
                Link(destination: url) {
                    Text("Open PR in GitHub ↗")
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

    private var failingCount: Int {
        pr.checks.filter { $0.conclusion == .failure || $0.conclusion == .error }.count
    }

    private var successCount: Int {
        pr.checks.filter { $0.conclusion == .success }.count
    }

    private var summaryTitle: String {
        switch pr.rollup {
        case .success:
            return "All checks passed"
        case .failure, .error:
            return "Some checks were not successful"
        case .pending, .expected:
            return "Checks in progress"
        case .unknown:
            return pr.title
        }
    }

    private var summarySubtitle: String {
        guard !pr.checks.isEmpty else { return pr.repository }
        let parts: [String] = [
            failingCount > 0 ? "\(failingCount) failing" : nil,
            successCount > 0 ? "\(successCount) successful" : nil,
        ].compactMap { $0 }
        let counts = parts.isEmpty ? "\(pr.checks.count) checks" : parts.joined(separator: " and ")
        return "\(counts) · \(pr.repository)"
    }
}

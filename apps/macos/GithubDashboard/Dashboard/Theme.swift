import SwiftUI
import GitHubDashboardKit

enum Theme {
    static let bg             = Color(red: 0x18/255, green: 0x18/255, blue: 0x1a/255)
    static let bgPanel        = Color(red: 0x1f/255, green: 0x1f/255, blue: 0x22/255)
    static let bgSection      = Color(red: 0x24/255, green: 0x24/255, blue: 0x28/255)
    static let border         = Color.white.opacity(0.12)
    static let borderStrong   = Color.white.opacity(0.28)
    static let text           = Color.white.opacity(0.75)
    static let textMuted      = Color.white.opacity(0.35)
    static let textFaint      = Color.white.opacity(0.15)
    static let accent         = Color(red: 0xf0/255, green: 0xc0/255, blue: 0x60/255)
    static let green          = Color(red: 0x6f/255, green: 0xcf/255, blue: 0x97/255)
    static let red            = Color(red: 0xeb/255, green: 0x57/255, blue: 0x57/255)
    static let orange         = Color(red: 0xf2/255, green: 0x99/255, blue: 0x4a/255)
    static let blue           = Color(red: 0x7c/255, green: 0xc2/255, blue: 0xff/255)
}

func statusColor(for rollup: RollupState) -> Color {
    switch rollup {
    case .success:            return Theme.green
    case .failure, .error:    return Theme.red
    case .pending, .expected: return Theme.orange
    case .unknown:            return Theme.textMuted
    }
}

struct Pill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(color, lineWidth: 1)
            )
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

struct ColumnHeader: View {
    let title: String
    let accent: Color
    let count: Int?
    var trailing: AnyView? = nil

    init(title: String, accent: Color, count: Int? = nil, trailing: AnyView? = nil) {
        self.title = title
        self.accent = accent
        self.count = count
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accent)
                    .frame(width: 3, height: 16)
                Text(title)
                    .font(.system(size: 12, design: .monospaced).weight(.medium))
                    .foregroundStyle(Theme.text)
            }
            Spacer()
            if let trailing { trailing }
            if let count { Pill(text: "\(count)", color: accent) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Theme.bgSection)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.border).frame(height: 1)
        }
    }
}

struct VBorder: View {
    var body: some View {
        Rectangle().fill(Theme.border).frame(width: 1)
    }
}

struct HBorder: View {
    var body: some View {
        Rectangle().fill(Theme.border).frame(height: 1)
    }
}

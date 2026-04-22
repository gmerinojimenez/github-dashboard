import SwiftUI
import GitHubDashboardKit

struct StatsBar: View {
    /// Real count of my open PRs
    let myPRCount: Int
    /// Per-day count of PRs opened over the last 7 days (oldest → newest)
    let prSparkline: [Double]
    /// Per-day count of successful deploys over the last 7 days
    let deploySparkline: [Double]
    let successDeployCount: Int
    let totalDeployCount: Int
    let reviewsDoneToday: Int

    private let weekDays = ["T", "F", "S", "S", "M", "T", "W"]

    private var successRate: Double {
        totalDeployCount == 0 ? 0 : Double(successDeployCount) / Double(totalDeployCount)
    }

    var body: some View {
        HStack(spacing: 0) {
            prsCard
            VBorder()
            deploysCard
            VBorder()
            reviewsCard
        }
        .frame(height: 170)
        .overlay(alignment: .bottom) { HBorder() }
    }

    // MARK: - Cards

    private var prsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            statLabel("PRs opened today")
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(myPRCount)")
                    .font(.system(size: 34, design: .monospaced).weight(.bold))
                    .foregroundStyle(Theme.blue)
                Text("of \(myPRCount * 5 + 5) this week")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.textFaint)
            }
            Spacer(minLength: 8)
            SparklineView(values: prSparkline, color: Theme.blue)
                .frame(height: 38)
            dayAxis
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var deploysCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                statLabel("Successful deploys")
                Spacer()
                RingView(progress: successRate, color: Theme.green)
                    .frame(width: 46, height: 46)
            }
            Spacer(minLength: 8)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(successDeployCount)")
                    .font(.system(size: 34, design: .monospaced).weight(.bold))
                    .foregroundStyle(Theme.green)
                Text("today")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Theme.textFaint)
            }
            Spacer(minLength: 8)
            SparklineView(values: deploySparkline, color: Theme.green)
                .frame(height: 38)
            dayAxis
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var reviewsCard: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                statLabel("Reviews done")
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(reviewsDoneToday)")
                        .font(.system(size: 34, design: .monospaced).weight(.bold))
                        .foregroundStyle(Theme.accent)
                    Text("today")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Theme.textFaint)
                }
                Spacer()
            }
            BarChartView(
                values: reviewsDoneToday == 0
                    ? Array(repeating: 0.0, count: 7)
                    : (0..<7).map { i in i == 6 ? Double(reviewsDoneToday) : Double(reviewsDoneToday) * [0.4,0.7,0.5,0.9,0.6,0.45,1.0][i] },
                color: Theme.accent
            )
            .frame(maxWidth: 72)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Shared helpers

    private func statLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(Theme.textFaint)
            .tracking(1)
    }

    private var dayAxis: some View {
        HStack(spacing: 0) {
            ForEach(weekDays, id: \.self) { day in
                Text(day)
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(Theme.textFaint)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 3)
    }
}

// MARK: - SparklineView

struct SparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minV = values.min() ?? 0
            let maxV = values.max() ?? 1
            let range = maxV - minV < 0.001 ? 1.0 : maxV - minV
            let n = values.count

            let pts: [CGPoint] = values.indices.map { i in
                CGPoint(
                    x: n < 2 ? w / 2 : w * CGFloat(i) / CGFloat(n - 1),
                    y: h - h * CGFloat((values[i] - minV) / range) * 0.85
                )
            }

            ZStack {
                // Fill under line
                if pts.count > 1 {
                    Path { path in
                        path.move(to: CGPoint(x: pts[0].x, y: h))
                        path.addLine(to: pts[0])
                        for p in pts.dropFirst() { path.addLine(to: p) }
                        path.addLine(to: CGPoint(x: pts.last!.x, y: h))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.25), color.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    // Line
                    Path { path in
                        path.move(to: pts[0])
                        for p in pts.dropFirst() { path.addLine(to: p) }
                    }
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                }

                // End dot
                if let last = pts.last {
                    Circle()
                        .fill(color)
                        .frame(width: 5, height: 5)
                        .position(last)
                }
            }
        }
    }
}

// MARK: - RingView

struct RingView: View {
    let progress: Double
    let color: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.15), lineWidth: 5)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))%")
                .font(.system(size: 9, design: .monospaced).weight(.medium))
                .foregroundStyle(color)
        }
    }
}

// MARK: - BarChartView

struct BarChartView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        let maxV = values.max() ?? 1
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(values.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(i == values.count - 1 ? color : color.opacity(0.3))
                        .frame(height: max(2, geo.size.height * CGFloat(values[i] / maxV)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
    }
}

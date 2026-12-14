import SwiftUI

struct MonitorSheet: View {
    @Environment(AppModel.self) private var model
    var thread: ChatThread

    private var modelShare: Double { 0.77 }
    private var cacheShare: Double { 0.16 }
    private var appShare: Double { 0.07 }

    var body: some View {
        VStack(spacing: 0) {
            SheetGrabber()
            HStack(alignment: .center, spacing: 8) {
                Text("推論モニター")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.text)
                if thread.isGenerating {
                    Text("生成中")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.forest)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.mint))
                }
                Spacer()
                Button {
                    model.closeMonitor()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Color(white: 0.94)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("閉じる")
            }
            .padding(.horizontal, 20)

            Text("\(model.activeModel?.name ?? "モデル")・この端末で実行中")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 14)

            HStack(spacing: 10) {
                metricCard(
                    title: "メモリ",
                    note: "8 GB中",
                    value: Theme.gb(thread.memoryGB),
                    points: [0.22, 0.24, 0.23, 0.26, 0.28, 0.27, 0.30, 0.29]
                )
                metricCard(
                    title: "CPU",
                    note: "6コア",
                    value: "\(thread.cpuPercent)%",
                    points: [0.18, 0.22, 0.48, 0.70, 0.74, 0.69, 0.71, 0.72]
                )
            }
            .padding(.horizontal, 16)

            Text("メモリの内訳")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 8)

            stackedBar
                .padding(.horizontal, 20)

            VStack(spacing: 10) {
                legendRow(color: Theme.memoryModel, title: "モデル本体", value: Theme.gb(thread.memoryGB * modelShare))
                legendRow(color: Theme.memoryKV, title: "会話の記憶（KVキャッシュ）", value: Theme.gb(thread.memoryGB * cacheShare))
                legendRow(color: Theme.memoryApp, title: "アプリ", value: Theme.gb(thread.memoryGB * appShare))
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            VStack(spacing: 0) {
                metricLine("生成速度", String(format: "%.1f tok/s", thread.tokensPerSecond))
                Divider().padding(.leading, 14)
                metricLine("最初の文字が出るまで", String(format: "%.1f 秒", thread.timeToFirstToken))
                Divider().padding(.leading, 14)
                HStack {
                    Text("端末の温度")
                        .foregroundStyle(Theme.text)
                    Spacer()
                    Text("通常")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.forest)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.mint))
                }
                .font(.system(size: 15))
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(white: 0.97))
            )
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(Color.white)
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: .black.opacity(0.12), radius: 20, y: -6)
        )
    }

    private func metricCard(title: String, note: String, value: String, points: [CGFloat]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondary)
                Spacer()
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
            }
            Text(value)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Theme.text)
            Sparkline(points: points)
                .frame(height: 36)
            Text("直近60秒")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.background)
        )
    }

    private var stackedBar: some View {
        GeometryReader { proxy in
            let gaps: CGFloat = 4
            let width = proxy.size.width - gaps
            HStack(spacing: 2) {
                Theme.memoryModel.frame(width: width * modelShare)
                Theme.memoryKV.frame(width: width * cacheShare)
                Theme.memoryApp.frame(width: width * appShare)
            }
            .clipShape(Capsule())
        }
        .frame(height: 10)
    }

    private func legendRow(color: Color, title: String, value: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.text)
                .monospacedDigit()
        }
    }

    private func metricLine(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .monospacedDigit()
        }
        .font(.system(size: 15))
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

struct Sparkline: View {
    var points: [CGFloat]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                area(in: proxy.size)
                    .fill(
                        LinearGradient(
                            colors: [Theme.memoryModel.opacity(0.28), Theme.memoryModel.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                line(in: proxy.size)
                    .stroke(Theme.memoryModel, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func line(in size: CGSize) -> Path {
        var path = Path()
        guard points.count > 1 else { return path }
        for (index, value) in points.enumerated() {
            let point = CGPoint(
                x: size.width * CGFloat(index) / CGFloat(points.count - 1),
                y: size.height * (1 - min(1, max(0, value)))
            )
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }

    private func area(in size: CGSize) -> Path {
        var path = line(in: size)
        guard points.count > 1 else { return path }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }
}

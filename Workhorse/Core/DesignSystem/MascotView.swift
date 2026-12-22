import SwiftUI

struct MascotView: View {
    var side: CGFloat = 104
    var onGreen: Bool = true

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: side * 0.24, style: .continuous)
                .fill(onGreen ? Color.white.opacity(0.08) : Color.white)
                .overlay {
                    RoundedRectangle(cornerRadius: side * 0.24, style: .continuous)
                        .strokeBorder(
                            onGreen ? Color.white.opacity(0.72) : Theme.forest.opacity(0.18),
                            lineWidth: max(1, side * 0.018)
                        )
                }
            MascotGlyph()
                .padding(side * 0.16)
        }
        .frame(width: side, height: side)
        .shadow(color: onGreen ? .clear : .black.opacity(0.05), radius: 8, y: 3)
    }
}

struct MascotAvatar: View {
    var side: CGFloat = 28

    var body: some View {
        MascotGlyph()
            .padding(side * 0.08)
            .frame(width: side, height: side)
            .background(Circle().fill(Color.white))
            .overlay(Circle().stroke(Theme.mint, lineWidth: 1))
    }
}

struct MascotGlyph: View {
    var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width, proxy.size.height)
            ZStack {
                horn(s: s, x: 0.22, lean: -0.18)
                horn(s: s, x: 0.78, lean: 0.18)

                RoundedRectangle(cornerRadius: s * 0.08, style: .continuous)
                    .fill(Color(red: 0.90, green: 0.27, blue: 0.27))
                    .frame(width: s * 0.70, height: s * 0.20)
                    .offset(y: -s * 0.24)

                Rectangle()
                    .fill(Color.white)
                    .frame(width: s * 0.10, height: s * 0.20)
                    .offset(y: -s * 0.24)

                Ellipse()
                    .fill(Color.white)
                    .frame(width: s * 0.78, height: s * 0.70)
                    .offset(y: s * 0.08)

                Ellipse()
                    .fill(Color(red: 0.78, green: 0.79, blue: 0.82))
                    .frame(width: s * 0.52, height: s * 0.34)
                    .offset(y: s * 0.22)

                eye(s: s, x: -0.13)
                eye(s: s, x: 0.13)

                Circle()
                    .fill(Color(red: 1.0, green: 0.62, blue: 0.70).opacity(0.9))
                    .frame(width: s * 0.10, height: s * 0.075)
                    .offset(x: -s * 0.22, y: s * 0.12)
                Circle()
                    .fill(Color(red: 1.0, green: 0.62, blue: 0.70).opacity(0.9))
                    .frame(width: s * 0.10, height: s * 0.075)
                    .offset(x: s * 0.22, y: s * 0.12)

                Smile()
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: max(1.2, s * 0.025), lineCap: .round))
                    .frame(width: s * 0.16, height: s * 0.09)
                    .offset(y: s * 0.16)

                Ellipse()
                    .fill(Color(red: 0.95, green: 0.45, blue: 0.55))
                    .frame(width: s * 0.07, height: s * 0.045)
                    .offset(y: s * 0.20)

                RoundedRectangle(cornerRadius: s * 0.06, style: .continuous)
                    .fill(Color(red: 0.98, green: 0.78, blue: 0.42))
                    .frame(width: s * 0.30, height: s * 0.10)
                    .offset(x: s * 0.30, y: s * 0.34)

                RoundedRectangle(cornerRadius: s * 0.12, style: .continuous)
                    .fill(Theme.mint)
                    .frame(width: s * 0.36, height: s * 0.26)
                    .offset(x: s * 0.30, y: s * 0.22)
                    .overlay {
                        HStack(spacing: s * 0.035) {
                            ForEach(0..<3, id: \.self) { _ in
                                Circle()
                                    .fill(Theme.forest)
                                    .frame(width: s * 0.045, height: s * 0.045)
                            }
                        }
                    }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func horn(s: CGFloat, x: CGFloat, lean: CGFloat) -> some View {
        Capsule()
            .fill(Color(red: 0.86, green: 0.22, blue: 0.24))
            .frame(width: s * 0.11, height: s * 0.20)
            .rotationEffect(.radians(lean))
            .offset(x: (x - 0.5) * s, y: -s * 0.34)
    }

    private func eye(s: CGFloat, x: CGFloat) -> some View {
        Circle()
            .fill(Theme.ink)
            .frame(width: s * 0.065, height: s * 0.065)
            .offset(x: x * s, y: s * 0.02)
    }
}

private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.2))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.2),
            control: CGPoint(x: rect.midX, y: rect.maxY)
        )
        return path
    }
}

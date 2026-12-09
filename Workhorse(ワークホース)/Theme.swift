import SwiftUI

enum Theme {
    static let forest = Color(red: 27 / 255, green: 99 / 255, blue: 87 / 255)
    static let forestChip = Color(red: 21 / 255, green: 82 / 255, blue: 74 / 255)
    static let forestDeep = Color(red: 16 / 255, green: 59 / 255, blue: 52 / 255)
    static let background = Color(red: 244 / 255, green: 248 / 255, blue: 247 / 255)
    static let mint = Color(red: 200 / 255, green: 239 / 255, blue: 220 / 255)
    static let text = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let secondary = Color(red: 118 / 255, green: 126 / 255, blue: 124 / 255)
    static let pill = Color(red: 236 / 255, green: 236 / 255, blue: 238 / 255)
    static let selectedRow = Color(red: 213 / 255, green: 232 / 255, blue: 230 / 255)
    static let sendRed = Color(red: 236 / 255, green: 69 / 255, blue: 68 / 255)
    static let accent = Color(red: 46 / 255, green: 150 / 255, blue: 104 / 255)
    static let liveDot = Color(red: 86 / 255, green: 214 / 255, blue: 132 / 255)
    static let ink = Color(red: 29 / 255, green: 29 / 255, blue: 31 / 255)
    static let lavender = Color(red: 210 / 255, green: 217 / 255, blue: 243 / 255)
    static let cream = Color(red: 251 / 255, green: 236 / 255, blue: 193 / 255)
    static let blushTile = Color(red: 253 / 255, green: 227 / 255, blue: 226 / 255)
    static let tileGray = Color(red: 236 / 255, green: 236 / 255, blue: 238 / 255)
    static let memoryModel = Color(red: 32 / 255, green: 150 / 255, blue: 126 / 255)
    static let memoryKV = Color(red: 224 / 255, green: 146 / 255, blue: 58 / 255)
    static let memoryApp = Color(red: 123 / 255, green: 126 / 255, blue: 212 / 255)
    static let hairline = Color.black.opacity(0.06)
    static let cardRadius: CGFloat = 20
    static let headerRadius: CGFloat = 28

    static func gb(_ value: Double) -> String {
        String(format: "%.1f GB", value)
    }
}

extension View {
    func softCard(radius: CGFloat = Theme.cardRadius) -> some View {
        background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.045), radius: 14, y: 5)
    }
}

struct SheetGrabber: View {
    var body: some View {
        Capsule()
            .fill(Color(white: 0.78))
            .frame(width: 36, height: 5)
            .padding(.top, 8)
            .padding(.bottom, 10)
    }
}

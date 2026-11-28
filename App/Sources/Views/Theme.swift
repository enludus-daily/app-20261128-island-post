import SwiftUI

/// 見た目の決まり：晴れた南の小島を真上から。エメラルドの海と白い砂、赤い郵便、白い壁に色とりどりの屋根。
/// 書体は丸ゴシック（太い数字で時刻を読む）。部品の角は丸く、影は海の色で短く落とす。
enum Theme {
    // 海（深い → 浅瀬 → 波の白）
    static let seaFar = Color(hex: 0x0B6A7A)
    static let sea = Color(hex: 0x1FA6A8)
    static let seaLight = Color(hex: 0x4CC9C0)
    static let shallow = Color(hex: 0x8FE3D6)
    static let foam = Color(hex: 0xF4FFFC)
    // 陸
    static let sand = Color(hex: 0xF6E8C6)
    static let sandDeep = Color(hex: 0xE6CF9C)
    static let grass = Color(hex: 0x93D271)
    static let grassDeep = Color(hex: 0x6DB451)
    static let hill = Color(hex: 0x7CBF5C)
    static let hillLine = Color(hex: 0x5A9E40)
    static let leaf = Color(hex: 0x3E9A52)
    static let leafDeep = Color(hex: 0x2B7A3E)
    static let trunk = Color(hex: 0x9A6B43)
    static let wall = Color(hex: 0xFFFDF7)
    static let wood = Color(hex: 0xC69563)
    // 郵便の赤（5 段階：accent / soft / deep / paper / 飾り）
    static let post = Color(hex: 0xE2412F)
    static let postSoft = Color(hex: 0xFFD9D2)
    static let postDeep = Color(hex: 0xA92A1F)
    static let paper = Color(hex: 0xFFFBF2)
    static let stamp = Color(hex: 0xF4B63F)
    // 文字（深い海の色）
    static let ink = Color(hex: 0x123F47)
    static let inkSoft = Color(hex: 0x3D6870)
    static let inkFaint = Color(hex: 0x6E9298)
    // 空と時刻
    static let sun = Color(hex: 0xFFC83D)
    static let dusk = Color(hex: 0xFF8A4C)
    static let night = Color(hex: 0x3B3F7A)
    static let express = Color(hex: 0xE2412F)
    static let parcel = Color(hex: 0xB9814B)
    static let letter = Color(hex: 0x2F80ED)
    static let heart = Color(hex: 0xFF6B8A)

    // 面（海ガラスの板）
    static let glass = Color.white.opacity(0.94)
    static let glassLine = Color(hex: 0xBFE9E2)

    // 角丸と余白の段階
    static let radiusS: CGFloat = 10
    static let radiusM: CGFloat = 16
    static let radiusL: CGFloat = 24
    static let gapS: CGFloat = 6
    static let gapM: CGFloat = 12
    static let gapL: CGFloat = 20

    // 書体（丸ゴシック）
    static func title(_ size: CGFloat = 26) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func head(_ size: CGFloat = 17) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .medium, design: .rounded) }
    static func number(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .black, design: .rounded).monospacedDigit() }
    static func small(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .semibold, design: .rounded) }

    static func color(_ kind: MailKind) -> Color {
        switch kind {
        case .letter: letter
        case .express: express
        case .parcel: parcel
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

/// 海ガラスの板（白い面・ミントの縁・海色の短い影）
struct GlassPanel: ViewModifier {
    var radius: CGFloat = Theme.radiusM
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.glass))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Theme.glassLine, lineWidth: 1.5))
            .shadow(color: Theme.seaFar.opacity(0.18), radius: 0, x: 0, y: 3)
    }
}

extension View {
    func glass(_ radius: CGFloat = Theme.radiusM) -> some View { modifier(GlassPanel(radius: radius)) }
}

/// おもちゃのように押し込めるボタン（下に濃い縁。押すと沈む）
struct ToyButtonStyle: ButtonStyle {
    var fill: Color = Theme.post
    var edge: Color = Theme.postDeep
    var text: Color = .white
    var height: CGFloat = 54

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(Theme.head(17))
            .foregroundStyle(text)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(edge).offset(y: pressed ? 1 : 4)
                    RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(fill)
                        .offset(y: pressed ? 1 : 0)
                }
            )
            .offset(y: pressed ? 2 : 0)
            .scaleEffect(pressed ? 0.97 : 1)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: pressed)
            .contentShape(Rectangle())
    }
}

/// 白いおもちゃのボタン（サブの操作）
extension ToyButtonStyle {
    static var white: ToyButtonStyle { ToyButtonStyle(fill: .white, edge: Theme.glassLine, text: Theme.ink, height: 50) }
}

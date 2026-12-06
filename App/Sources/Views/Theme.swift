import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// 高い空を横から：区間が進むと空の色が変わる（北の灰青の夜明け → 昼の青 → 南の金色の夕方）。
/// 雲は大きくやわらかい白、雷雲は紫、風は白い流線、鳥は濃いシルエットに白い腹の線
enum Theme {
    // 文字（明るい空の上は濃い藍、暗い所はクリーム）
    static let ink = Color(hex: 0x1C2A44)
    static let inkSoft = Color(hex: 0x3A4B68)
    static let cloud = Color(hex: 0xFBFCFD)
    static let cloudShade = Color(hex: 0xDCE5EE)
    static let mist = Color(hex: 0xEEF3F8)
    // 空の地（ホーム・シート）
    static let high = Color(hex: 0x2D4A78)
    static let highDeep = Color(hex: 0x1A2D50)
    static let sun = Color(hex: 0xF2B544)
    static let sunLight = Color(hex: 0xFFE3A3)
    static let sunDeep = Color(hex: 0xC7862A)
    static let storm = Color(hex: 0x5D4E8C)
    static let stormDeep = Color(hex: 0x3D3266)
    static let bolt = Color(hex: 0xFFE07A)
    static let hawk = Color(hex: 0x6B4A2E)
    static let danger = Color(hex: 0xC4493B)
    static let rest = Color(hex: 0x3E8E7E)
    static let restLight = Color(hex: 0x9ED9C6)
    static let mountain = Color(hex: 0x6E7FA0)
    static let mountainDeep = Color(hex: 0x4D5C7C)
    static let snow = Color(hex: 0xF4F7FB)
    static let wind = Color.white

    /// 区間の空（上・下の色）
    static func sky(_ tier: Int) -> (Color, Color) {
        switch tier {
        case 0: (Color(hex: 0x7E95B3), Color(hex: 0xD3DCE4))
        case 1: (Color(hex: 0x8DB6D8), Color(hex: 0xE6EFF2))
        case 2: (Color(hex: 0x5F9FD8), Color(hex: 0xC6E3F3))
        case 3: (Color(hex: 0x4E8FCF), Color(hex: 0xB4DAF0))
        case 4: (Color(hex: 0x6C91C4), Color(hex: 0xEAD9B4))
        case 5: (Color(hex: 0xC98E63), Color(hex: 0xF3D49C))
        default: (Color(hex: 0x9B6B7E), Color(hex: 0xF0B98A))
        }
    }

    /// 地上の色（地面・遠くの地面）
    static func ground(_ tier: Int) -> (Color, Color) {
        switch tier {
        case 0: (Color(hex: 0x5E7A6A), Color(hex: 0x8AA195))
        case 1: (Color(hex: 0x7FA35E), Color(hex: 0xA8C384))
        case 2: (Color(hex: 0x9DB85A), Color(hex: 0xC6D58A))
        case 3: (Color(hex: 0x6E9A5C), Color(hex: 0x5D95C2))
        case 4: (Color(hex: 0x6B7D62), Color(hex: 0x95A28A))
        case 5: (Color(hex: 0xC9A774), Color(hex: 0x4F7FA8))
        default: (Color(hex: 0x6F7A58), Color(hex: 0x4A6F94))
        }
    }

    /// 明るい空か（文字の色を決める）
    static func lightSky(_ tier: Int) -> Bool { tier != 6 }

    // 角丸の段階（雲のようにまるい）
    static let radiusS: CGFloat = 10
    static let radiusM: CGFloat = 18
    static let radiusL: CGFloat = 28

    // 書体：見出しと数字はまるい太字（空の看板）、本文はふつうの書体
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static func label(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font { .system(size: size, weight: weight, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .regular) }
}

/// 雲の形のカード（白くやわらかい）
struct CloudCard: ViewModifier {
    var tint: Color = Theme.cloud
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous)
                    .fill(tint.opacity(0.94))
                    .shadow(color: Theme.highDeep.opacity(0.18), radius: 14, y: 6)
            }
    }
}

extension View {
    func cloudCard(_ tint: Color = Theme.cloud) -> some View { modifier(CloudCard(tint: tint)) }
}

/// 下に固定する主なボタン（まるい札。主役は夕日の金、ほかは白い雲）
struct SkyButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(prominent ? 18 : 15, .bold))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: prominent ? 56 : 50)
            .background {
                Capsule(style: .continuous)
                    .fill(prominent ? AnyShapeStyle(LinearGradient(colors: [Theme.sunLight, Theme.sun], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Theme.cloud))
                    .overlay(Capsule(style: .continuous).stroke(prominent ? Theme.sunDeep.opacity(0.6) : Theme.cloudShade, lineWidth: 1))
                    .shadow(color: prominent ? Theme.sunDeep.opacity(0.55) : Theme.highDeep.opacity(0.25), radius: 0, y: configuration.isPressed ? 1 : 4)
            }
            .offset(y: configuration.isPressed ? 3 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

/// 小さな見出しのラベル（字間を開ける）
struct SmallCaps: View {
    let text: String
    var color: Color = Theme.inkSoft
    var body: some View {
        Text(text.uppercased())
            .font(Theme.label(11, .bold))
            .kerning(1.4)
            .foregroundStyle(color)
    }
}

/// 星の並び
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 14
    var empty: Color = Theme.inkSoft.opacity(0.35)
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { k in
                Image(systemName: k < stars ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(k < stars ? Theme.sun : empty)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("星 %d / 3", "%d of 3 stars", stars))
    }
}

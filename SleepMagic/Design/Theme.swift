import SwiftUI

enum Theme {
    static let night = Color(hex: 0x16213D)
    static let deepNight = Color(hex: 0x0B1226)
    static let gold = Color(hex: 0xF2C96B)
    static let goldLight = Color(hex: 0xF7DB93)
    static let goldPale = Color(hex: 0xFFE7A6)
    static let goldDeep = Color(hex: 0xE9A93F)
    static let cream = Color(hex: 0xF4EEDF)
    static let link = Color(hex: 0xBFD0F2)
    static let seal = Color(hex: 0xE7745C)
    static let skyTop = Color(hex: 0x2B3B6B)
    static let skyBottom = Color(hex: 0x1B2748)
    static let core = Color(hex: 0x6E7FC9)
    static let rem = Color(hex: 0x9A86D9)
    static let deep = Color(hex: 0x3E5BA8)
    static let star = Color(hex: 0xFFF3C9)

    static let ringGradient = AngularGradient(colors: [goldPale, goldDeep, goldPale], center: .center,
                                              startAngle: .degrees(-90), endAngle: .degrees(270))

    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Night-blue page background with a faint washi-paper texture.
struct WashiBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.night, Color(hex: 0x121B33)], startPoint: .top, endPoint: .bottom)
            Image("WashiTile")
                .resizable(resizingMode: .tile)
                .opacity(0.07)
                .blendMode(.screen)
        }
        .ignoresSafeArea()
    }
}

/// Liquid Glass card: `.glassEffect` on iOS 26, a material fallback before.
struct GlassCard: ViewModifier {
    var radius: CGFloat = 28
    var padding: CGFloat = 16

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let inner = content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            inner
                .background(shape.fill(LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.03)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing)))
                .glassEffect(.regular.tint(Theme.night.opacity(0.25)), in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        } else {
            fallback(inner, shape)
        }
        #else
        fallback(inner, shape)
        #endif
    }

    @ViewBuilder
    private func fallback(_ v: some View, _ shape: RoundedRectangle) -> some View {
        v
            .background(shape.fill(.ultraThinMaterial))
            .background(shape.fill(LinearGradient(colors: [Color.white.opacity(0.14), Color.white.opacity(0.04)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
            .shadow(color: Color(hex: 0x060A19, opacity: 0.45), radius: 15, x: 0, y: 12)
    }
}

extension View {
    func glassCard(radius: CGFloat = 28, padding: CGFloat = 16) -> some View {
        modifier(GlassCard(radius: radius, padding: padding))
    }
}

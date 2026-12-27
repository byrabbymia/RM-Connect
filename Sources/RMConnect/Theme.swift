import AppKit
import RMConnectCore
import SwiftUI

struct ThemePalette {
    let mode: AppThemeMode
    let usesGlassMaterial: Bool
    let nsMaterial: NSVisualEffectView.Material
    let windowTint: Color

    let background: Color
    let card: Color
    let cardElevated: Color
    let inputFill: Color
    let terminalFill: Color

    let border: Color
    let borderHover: Color
    let specularTop: Color

    let accent: Color
    let accentHover: Color
    let accentPressed: Color
    let accentSoft: Color
    let accentForeground: Color

    let textPrimary: Color
    let textSecondary: Color
    let textMuted: Color

    let success: Color
    let warning: Color
    let error: Color

    static let electricBlue = Color(hex: 0x315CFF)
    static let inkBlack = Color(hex: 0x080B12)
    static let pureBlack = Color(hex: 0x000000)
    static let offWhite = Color(hex: 0xF5F6FA)
    static let coolGray = Color(hex: 0xAAB7D1)

    static func forMode(_ mode: AppThemeMode) -> ThemePalette {
        switch mode {
        case .electricGlass:
            return ThemePalette(
                mode: mode,
                usesGlassMaterial: true,
                nsMaterial: .hudWindow,
                windowTint: Color(hex: 0x080B12, alpha: 0.64),
                background: Color(hex: 0x080B12, alpha: 0.46),
                card: Color(hex: 0x0E1320, alpha: 0.72),
                cardElevated: Color(hex: 0x161D30, alpha: 0.82),
                inputFill: Color(hex: 0x080B12, alpha: 0.68),
                terminalFill: Color(hex: 0x05070D, alpha: 0.84),
                border: Color(hex: 0xF5F6FA, alpha: 0.13),
                borderHover: Color(hex: 0x315CFF, alpha: 0.72),
                specularTop: Color(hex: 0xAAB7D1, alpha: 0.24),
                accent: electricBlue,
                accentHover: Color(hex: 0x4A70FF),
                accentPressed: Color(hex: 0x2246D8),
                accentSoft: Color(hex: 0x315CFF, alpha: 0.20),
                accentForeground: offWhite,
                textPrimary: offWhite,
                textSecondary: coolGray,
                textMuted: Color(hex: 0xAAB7D1, alpha: 0.58),
                success: Color(hex: 0x34D399),
                warning: Color(hex: 0xFBBF24),
                error: Color(hex: 0xF87171)
            )

        case .appleGlass:
            return ThemePalette(
                mode: mode,
                usesGlassMaterial: true,
                nsMaterial: .underWindowBackground,
                windowTint: Color(hex: 0x0D1220, alpha: 0.36),
                background: Color.clear,
                card: Color(hex: 0xF5F6FA, alpha: 0.08),
                cardElevated: Color(hex: 0xF5F6FA, alpha: 0.14),
                inputFill: Color(hex: 0x080B12, alpha: 0.38),
                terminalFill: Color(hex: 0x080B12, alpha: 0.62),
                border: Color(hex: 0xF5F6FA, alpha: 0.20),
                borderHover: Color(hex: 0x315CFF, alpha: 0.76),
                specularTop: Color(hex: 0xF5F6FA, alpha: 0.32),
                accent: electricBlue,
                accentHover: Color(hex: 0x4D73FF),
                accentPressed: Color(hex: 0x2549DC),
                accentSoft: Color(hex: 0x315CFF, alpha: 0.22),
                accentForeground: offWhite,
                textPrimary: offWhite,
                textSecondary: Color(hex: 0xAAB7D1, alpha: 0.92),
                textMuted: Color(hex: 0xAAB7D1, alpha: 0.60),
                success: Color(hex: 0x34D399),
                warning: Color(hex: 0xFBBF24),
                error: Color(hex: 0xF87171)
            )

        case .inkBlack:
            return ThemePalette(
                mode: mode,
                usesGlassMaterial: false,
                nsMaterial: .windowBackground,
                windowTint: inkBlack,
                background: inkBlack,
                card: Color(hex: 0x0F131D),
                cardElevated: Color(hex: 0x171D2B),
                inputFill: Color(hex: 0x090C14),
                terminalFill: Color(hex: 0x05070C),
                border: Color(hex: 0xAAB7D1, alpha: 0.14),
                borderHover: Color(hex: 0x315CFF, alpha: 0.80),
                specularTop: Color(hex: 0xAAB7D1, alpha: 0.12),
                accent: electricBlue,
                accentHover: Color(hex: 0x4A70FF),
                accentPressed: Color(hex: 0x2246D8),
                accentSoft: Color(hex: 0x315CFF, alpha: 0.18),
                accentForeground: offWhite,
                textPrimary: offWhite,
                textSecondary: coolGray,
                textMuted: Color(hex: 0xAAB7D1, alpha: 0.54),
                success: Color(hex: 0x34D399),
                warning: Color(hex: 0xFBBF24),
                error: Color(hex: 0xEF4444)
            )
        }
    }
}

private struct ThemePaletteKey: EnvironmentKey {
    static let defaultValue = ThemePalette.forMode(.electricGlass)
}

extension EnvironmentValues {
    var palette: ThemePalette {
        get { self[ThemePaletteKey.self] }
        set { self[ThemePaletteKey.self] = newValue }
    }
}

enum BrandAssets {
    static let logoImage: NSImage? = {
        if let url = Bundle.main.url(forResource: "BrandLogo", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        let devURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/BrandLogo.png")
        return NSImage(contentsOf: devURL)
    }()

    static let menuBarTemplateImage: NSImage? = {
        let img: NSImage? = {
            if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
               let loaded = NSImage(contentsOf: url) {
                return loaded
            }
            let devURL = URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent()
                .appendingPathComponent("Resources/MenuBarIcon@2x.png")
            return NSImage(contentsOf: devURL)
        }()
        if let img {
            img.isTemplate = true
            img.size = NSSize(width: 24, height: 14)
        }
        return img
    }()
}

struct VisualEffectGlass: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

struct GlassWindowBackdrop: View {
    let palette: ThemePalette

    var body: some View {
        ZStack {
            if palette.usesGlassMaterial {
                VisualEffectGlass(material: palette.nsMaterial, blendingMode: .behindWindow)
                    .ignoresSafeArea()
                palette.windowTint
                    .ignoresSafeArea()

                // Subtle Electric Blue radial aura & curved glass frame motif matching @byrabbymia brand identity
                RadialGradient(
                    colors: [
                        ThemePalette.electricBlue.opacity(palette.mode == .appleGlass ? 0.14 : 0.19),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 360
                )
                .ignoresSafeArea()

                GeometryReader { geo in
                    ZStack {
                        RoundedRectangle(cornerRadius: 48, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        ThemePalette.electricBlue.opacity(0.28),
                                        ThemePalette.coolGray.opacity(0.06),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.4
                            )
                            .frame(width: geo.size.width * 0.72, height: geo.size.height * 0.56)
                            .rotationEffect(.degrees(-8))
                            .offset(x: geo.size.width * 0.24, y: -geo.size.height * 0.18)

                        RoundedRectangle(cornerRadius: 44, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        ThemePalette.electricBlue.opacity(0.20)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                            .frame(width: geo.size.width * 0.58, height: geo.size.height * 0.42)
                            .rotationEffect(.degrees(-8))
                            .offset(x: -geo.size.width * 0.26, y: geo.size.height * 0.34)
                    }
                    .drawingGroup(opaque: false)
                    .allowsHitTesting(false)
                }
                .ignoresSafeArea()
            } else {
                ThemePalette.inkBlack
                    .ignoresSafeArea()
            }
        }
    }
}

struct SheetWindowBackdrop: View {
    let palette: ThemePalette

    var body: some View {
        ZStack {
            ThemePalette.inkBlack
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    ThemePalette.electricBlue.opacity(0.16),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 15,
                endRadius: 340
            )
            .ignoresSafeArea()
        }
    }
}

struct GlassCardModifier: ViewModifier {
    @Environment(\.palette) private var palette
    var cornerRadius: CGFloat = 14
    var highlightBorder: Color? = nil

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                highlightBorder ?? palette.specularTop,
                                highlightBorder ?? palette.border
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 14, highlightBorder: Color? = nil) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, highlightBorder: highlightBorder))
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

@MainActor
final class StateBox<Value>: ObservableObject {
    @Published var value: Value

    init(_ value: Value) {
        self.value = value
    }
}

struct HoverSurfaceModifier: ViewModifier {
    let normalBackground: Color
    let hoverBackground: Color
    let normalBorder: Color
    let hoverBorder: Color
    let cornerRadius: CGFloat
    var isEnabled: Bool = true

    @StateObject private var hoverBox = StateBox(false)

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(hoverBox.value && isEnabled ? hoverBackground : normalBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(hoverBox.value && isEnabled ? hoverBorder : normalBorder, lineWidth: 1)
            )
            .animation(.easeOut(duration: 0.14), value: hoverBox.value)
            .onHover { hovering in
                hoverBox.value = hovering
            }
    }
}

extension View {
    func hoverSurface(
        normalBackground: Color,
        hoverBackground: Color,
        normalBorder: Color,
        hoverBorder: Color,
        cornerRadius: CGFloat = 10,
        isEnabled: Bool = true
    ) -> some View {
        modifier(HoverSurfaceModifier(
            normalBackground: normalBackground,
            hoverBackground: hoverBackground,
            normalBorder: normalBorder,
            hoverBorder: hoverBorder,
            cornerRadius: cornerRadius,
            isEnabled: isEnabled
        ))
    }
}

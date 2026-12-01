import SwiftUI

/// Authentic iOS 26 / macOS 26 Liquid Glass surface modifier with seamless fallback to
/// Cosmic Minimalist hull styling (and full Reduce Transparency accessibility support).
public struct BrillySurfaceModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let style: SurfaceStyle
    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool

    public func body(content: Content) -> some View {
        if style == .liquidGlass && !reduceTransparency {
            if #available(iOS 26.0, macOS 26.0, *) {
                let baseGlass: Glass = {
                    var g = Glass.regular
                    if let tint {
                        g = g.tint(tint.opacity(0.24))
                    }
                    if interactive {
                        g = g.interactive()
                    }
                    return g
                }()
                content
                    .glassEffect(baseGlass, in: .rect(cornerRadius: cornerRadius))
            } else {
                // Pre-iOS 26 frosted Liquid Glass fallback
                content
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                    .fill((tint ?? BrillyPalette.brillyTeal).opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                    .strokeBorder(
                                        LinearGradient(
                                            colors: [Color.white.opacity(0.32), Color.white.opacity(0.06)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 1
                                    )
                            )
                    )
            }
        } else {
            // Cosmic Minimalist hull card (#0F172A + crisp subtle border)
            content
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(BrillyPalette.hullBg.opacity(reduceTransparency ? 1.0 : 0.92))
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(
                                    (tint ?? Color.white).opacity(tint == nil ? 0.12 : 0.34),
                                    lineWidth: 1
                                )
                        )
                )
        }
    }
}

public struct BrillyCapsuleButtonModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let style: SurfaceStyle
    let tint: Color

    public func body(content: Content) -> some View {
        if style == .liquidGlass && !reduceTransparency {
            if #available(iOS 26.0, macOS 26.0, *) {
                content
                    .glassEffect(.regular.tint(tint.opacity(0.35)).interactive(), in: .capsule)
            } else {
                content
                    .background(Capsule().fill(.ultraThinMaterial))
                    .overlay(Capsule().fill(tint.opacity(0.22)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
            }
        } else if reduceTransparency {
            content
                .background(
                    Capsule()
                        .fill(BrillyPalette.hullBg)
                        .overlay(Capsule().fill(tint.opacity(0.28)))
                )
                .overlay(Capsule().strokeBorder(tint.opacity(0.65), lineWidth: 1.2))
        } else {
            content
                .background(Capsule().fill(tint.opacity(0.20)))
                .overlay(Capsule().strokeBorder(tint.opacity(0.45), lineWidth: 1))
        }
    }
}

/// Groups neighboring Liquid Glass controls inside `GlassEffectContainer` on iOS 26+ so their edges fluidly morph.
public struct BrillyGlassCluster<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let style: SurfaceStyle
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    public init(style: SurfaceStyle, spacing: CGFloat = 12, @ViewBuilder content: @escaping () -> Content) {
        self.style = style
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        if style == .liquidGlass && !reduceTransparency {
            if #available(iOS 26.0, macOS 26.0, *) {
                GlassEffectContainer(spacing: spacing) {
                    content()
                }
            } else {
                content()
            }
        } else {
            content()
        }
    }
}

/// Rich dark cosmic background that gives Liquid Glass surfaces real luminous depth to refract.
public struct CosmicVoidBackdrop: View {
    let style: SurfaceStyle

    public init(style: SurfaceStyle) {
        self.style = style
    }

    public var body: some View {
        ZStack {
            BrillyPalette.voidBg.ignoresSafeArea()
            if style == .liquidGlass {
                RadialGradient(
                    colors: [BrillyPalette.brillyTeal.opacity(0.22), .clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 360
                )
                .ignoresSafeArea()

                RadialGradient(
                    colors: [BrillyPalette.warpPurple.opacity(0.20), .clear],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: 400
                )
                .ignoresSafeArea()

                RadialGradient(
                    colors: [BrillyPalette.blunderRose.opacity(0.10), .clear],
                    center: .center,
                    startRadius: 20,
                    endRadius: 340
                )
                .ignoresSafeArea()
            } else {
                RadialGradient(
                    colors: [BrillyPalette.hullBg.opacity(0.75), BrillyPalette.voidBg],
                    center: .top,
                    startRadius: 20,
                    endRadius: 520
                )
                .ignoresSafeArea()
            }
        }
    }
}

public extension View {
    func brillySurface(
        _ style: SurfaceStyle,
        cornerRadius: CGFloat = 20,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(BrillySurfaceModifier(style: style, cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    func brillyGlassPill(_ style: SurfaceStyle, tint: Color = BrillyPalette.brillyTeal) -> some View {
        modifier(BrillyCapsuleButtonModifier(style: style, tint: tint))
    }

    @ViewBuilder
    func brillySoftScrollEdge() -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            self
                .scrollBounceBehavior(.basedOnSize)
                .scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            self
                .scrollBounceBehavior(.basedOnSize)
        }
        #else
        self
            .scrollBounceBehavior(.basedOnSize)
        #endif
    }

    @ViewBuilder
    func brillyTabBarChrome(_ style: SurfaceStyle) -> some View {
        #if os(iOS)
        if style == .liquidGlass {
            if #available(iOS 26.0, *) {
                self.toolbarBackgroundVisibility(.automatic, for: .tabBar)
            } else {
                self
                    .toolbarBackground(.ultraThinMaterial, for: .tabBar)
                    .toolbarBackground(.visible, for: .tabBar)
            }
        } else {
            self
                .toolbarBackground(Color(hex: 0x0E121A).opacity(0.94), for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
        #else
        self
        #endif
    }
}

/// Centralized 120Hz Crisp & Snappy motion curves for BrillyDer, with automatic iOS Reduce Motion degradation.
public enum BrillyMotion {
    /// Silky, fast piece glide across squares (~155ms) — never slows rapid stepping or play.
    public static let pieceGlide: Animation = .spring(response: 0.16, dampingFraction: 0.88)
    /// Crisp spring-pop for move classification badges (`!!`, `!`, `★`, `??`) and medallions.
    public static let badgePop: Animation = .spring(response: 0.24, dampingFraction: 0.68)
    /// Fluid sliding capsule highlight for `matchedGeometryEffect` segmented pill bars.
    public static let pillSlide: Animation = .spring(response: 0.24, dampingFraction: 0.84)
    /// Clean rolling digits & eval bar updates.
    public static let numeric: Animation = .snappy(duration: 0.20)
    /// Smooth sweep for Insights Accuracy Ring & Phase bars.
    public static let ringSweep: Animation = .easeOut(duration: 0.62)
    /// Subtle cross-fade for coaching cards and status banners.
    public static let cardSwap: Animation = .easeOut(duration: 0.16)

    public static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.10) : animation
    }
}

/// Subtle choreographed card entrance (10pt rise + opacity ease) capped at the top 5 visible cards.
/// Automatically degrades to instant visibility when iOS Reduce Motion is enabled.
public struct BrillyStaggeredAppearModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared: Bool = false

    public func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: (appeared || reduceMotion) ? 0 : 10)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    let delay = Double(min(index, 5)) * 0.045
                    withAnimation(.spring(response: 0.40, dampingFraction: 0.86).delay(delay)) {
                        appeared = true
                    }
                }
            }
    }
}

/// Ultra-subtle periodic specular glass sheen across primary CTA pills.
/// Automatically pauses when iOS Reduce Motion is enabled.
public struct BrillySheenModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepProgress: CGFloat = -1.2
    @State private var sheenTask: Task<Void, Never>? = nil

    public func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        LinearGradient(
                            colors: [.clear, Color.white.opacity(0.22), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: w * 0.42)
                        .rotationEffect(.degrees(18))
                        .offset(x: sweepProgress * w)
                        .allowsHitTesting(false)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                guard !reduceMotion else { return }
                sheenTask?.cancel()
                sheenTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(900))
                    while !Task.isCancelled {
                        sweepProgress = -0.8
                        withAnimation(.easeInOut(duration: 1.05)) {
                            sweepProgress = 1.45
                        }
                        try? await Task.sleep(for: .milliseconds(4600))
                    }
                }
            }
            .onDisappear {
                sheenTask?.cancel()
                sheenTask = nil
            }
    }
}

public extension View {
    func brillyStaggeredAppear(index: Int) -> some View {
        modifier(BrillyStaggeredAppearModifier(index: index))
    }

    func brillySheen(cornerRadius: CGFloat = 16) -> some View {
        modifier(BrillySheenModifier(cornerRadius: cornerRadius))
    }

    /// Subtle trailing edge fade for horizontal chip strips so overflow reads as intentionally scrollable.
    func brillyHorizontalScrollFade(trailingWidth: CGFloat = 18) -> some View {
        mask {
            HStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: trailingWidth)
            }
        }
    }
}

/// Crisp native tactile scale-down press style (`scaleEffect(0.98)`) for navigation pills and primary controls.
public struct BrillyPressScaleStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

private struct BrillyPressObserverButtonStyle: ButtonStyle {
    let onPressChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.78), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                onPressChanged(pressed)
            }
    }
}

/// Tap for a single step, or press & hold (`>= 260ms`) to turbo-scrub rapidly with progressive acceleration
/// (`110ms` -> `65ms` -> `40ms` per tick). Uses `ButtonStyle.isPressed` so it never interferes with `ScrollView` or VoiceOver.
public struct BrillyTurboStepButton<Label: View>: View {
    private let onSingleStep: () -> Void
    private let onTurboStep: (_ tickIndex: Int) -> Bool
    private let onTurboStateChanged: ((Bool) -> Void)?
    private let label: (_ isTurbo: Bool) -> Label

    @State private var holdTask: Task<Void, Never>? = nil
    @State private var holdGeneration: Int = 0
    @State private var isTurbo: Bool = false
    @State private var didFireTurbo: Bool = false

    public init(
        onSingleStep: @escaping () -> Void,
        onTurboStep: @escaping (_ tickIndex: Int) -> Bool,
        onTurboStateChanged: ((Bool) -> Void)? = nil,
        @ViewBuilder label: @escaping (_ isTurbo: Bool) -> Label
    ) {
        self.onSingleStep = onSingleStep
        self.onTurboStep = onTurboStep
        self.onTurboStateChanged = onTurboStateChanged
        self.label = label
    }

    public var body: some View {
        Button {
            if didFireTurbo {
                didFireTurbo = false
                return
            }
            onSingleStep()
        } label: {
            label(isTurbo)
        }
        .buttonStyle(BrillyPressObserverButtonStyle { pressed in
            if pressed {
                startHoldTimer()
            } else {
                stopHoldTimer()
            }
        })
        .onDisappear {
            stopHoldTimer()
        }
    }

    private func startHoldTimer() {
        holdTask?.cancel()
        holdGeneration &+= 1
        let gen = holdGeneration
        didFireTurbo = false
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled && holdGeneration == gen else { return }
            isTurbo = true
            didFireTurbo = true
            onTurboStateChanged?(true)

            var tick = 0
            while !Task.isCancelled && holdGeneration == gen {
                let progressed = onTurboStep(tick)
                if !progressed { break }
                tick += 1
                let delayMs: Int = tick < 4 ? 110 : (tick < 12 ? 65 : 40)
                try? await Task.sleep(for: .milliseconds(delayMs))
            }
            guard !Task.isCancelled && holdGeneration == gen else { return }
            isTurbo = false
            onTurboStateChanged?(false)
        }
    }

    private func stopHoldTimer() {
        holdGeneration &+= 1
        holdTask?.cancel()
        holdTask = nil
        if isTurbo {
            isTurbo = false
            onTurboStateChanged?(false)
        }
    }
}

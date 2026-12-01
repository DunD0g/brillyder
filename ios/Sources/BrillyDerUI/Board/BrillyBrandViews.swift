import SwiftUI

/// Official Brilly/Der split-crown emblem (cyan `!!` left / rose `??` right inside a cosmic ring),
/// matching the Web PWA `icon.svg` and iOS AppIcon.
public struct BrillyLogoMark: View {
    public let size: CGFloat
    public let circular: Bool

    public init(size: CGFloat = 30, circular: Bool = true) {
        self.size = size
        self.circular = circular
    }

    public var body: some View {
        Canvas { ctx, sz in
            let s = min(sz.width, sz.height)
            let ox = (sz.width - s) / 2
            let oy = (sz.height - s) / 2
            ctx.translateBy(x: ox, y: oy)
            let k = s / 100.0

            // 1. Deep Cosmic Medallion Fill + Subtle Split Ambient Glow
            let bgRect = CGRect(x: 0, y: 0, width: s, height: s)
            let bgPath: Path = circular
                ? Path(ellipseIn: bgRect)
                : Path(roundedRect: bgRect, cornerRadius: s * 0.24)

            ctx.fill(bgPath, with: .color(Color(hex: 0x0B1222)))
            ctx.fill(
                bgPath,
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0x22D3EE).opacity(0.26), .clear]),
                    center: CGPoint(x: 24 * k, y: 34 * k),
                    startRadius: 2 * k,
                    endRadius: 52 * k
                )
            )
            ctx.fill(
                bgPath,
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFB7185).opacity(0.26), .clear]),
                    center: CGPoint(x: 76 * k, y: 34 * k),
                    startRadius: 2 * k,
                    endRadius: 52 * k
                )
            )

            // 2. Signature Split Outer Arcs (Left Cyan / Right Rose)
            let arcRadius = 41.5 * k
            let center = CGPoint(x: 50 * k, y: 50 * k)
            let arcWidth = max(1.8, 3.8 * k)

            var leftArc = Path()
            leftArc.addArc(
                center: center,
                radius: arcRadius,
                startAngle: .degrees(102),
                endAngle: .degrees(258),
                clockwise: false
            )
            ctx.stroke(
                leftArc,
                with: .color(Color(hex: 0x22D3EE).opacity(0.75)),
                style: StrokeStyle(lineWidth: arcWidth, lineCap: .round)
            )

            var rightArc = Path()
            rightArc.addArc(
                center: center,
                radius: arcRadius,
                startAngle: .degrees(-78),
                endAngle: .degrees(78),
                clockwise: false
            )
            ctx.stroke(
                rightArc,
                with: .color(Color(hex: 0xFB7185).opacity(0.75)),
                style: StrokeStyle(lineWidth: arcWidth, lineCap: .round)
            )

            // 3. Split Crown Geometry (Left Half Teal-Cyan / Right Half Blunder-Rose)
            var crown = Path()
            crown.move(to: CGPoint(x: 27 * k, y: 65 * k))
            crown.addLine(to: CGPoint(x: 32 * k, y: 36 * k))
            crown.addLine(to: CGPoint(x: 45 * k, y: 48 * k))
            crown.addLine(to: CGPoint(x: 50 * k, y: 26 * k))
            crown.addLine(to: CGPoint(x: 55 * k, y: 48 * k))
            crown.addLine(to: CGPoint(x: 68 * k, y: 36 * k))
            crown.addLine(to: CGPoint(x: 73 * k, y: 65 * k))
            crown.closeSubpath()

            let baseBand = Path(
                roundedRect: CGRect(x: 25 * k, y: 69 * k, width: 50 * k, height: 10.5 * k),
                cornerRadius: 3.5 * k
            )

            let splitGradient = GraphicsContext.Shading.linearGradient(
                Gradient(stops: [
                    .init(color: Color(hex: 0x2DD4BF), location: 0.00),
                    .init(color: Color(hex: 0x06B6D4), location: 0.495),
                    .init(color: Color(hex: 0xF43F5E), location: 0.505),
                    .init(color: Color(hex: 0xFB7185), location: 1.00),
                ]),
                startPoint: CGPoint(x: 25 * k, y: 50 * k),
                endPoint: CGPoint(x: 75 * k, y: 50 * k)
            )

            ctx.fill(crown, with: splitGradient)
            ctx.fill(baseBand, with: splitGradient)
            ctx.stroke(crown, with: .color(Color.white.opacity(0.28)), lineWidth: max(0.6, 1.0 * k))
            ctx.stroke(baseBand, with: .color(Color.white.opacity(0.28)), lineWidth: max(0.6, 1.0 * k))

            // 4. Tiny glowing !! & ?? accents when large enough to read crisply
            if s >= 26 {
                let markSize = max(7.0, 12.5 * k)
                let brilText = Text("!!")
                    .font(.system(size: markSize, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0x22D3EE))
                let derText = Text("??")
                    .font(.system(size: markSize, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xFB7185))
                ctx.draw(brilText, at: CGPoint(x: 27 * k, y: 27 * k), anchor: .center)
                ctx.draw(derText, at: CGPoint(x: 73 * k, y: 27 * k), anchor: .center)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Signature dual-tone `Brilly/Der` wordmark matching the Web PWA palette
/// (luminous teal `Brilly` + crisp tilted `/` divider + blunder-rose `Der`).
public struct BrillyWordmarkView: View {
    public let fontSize: CGFloat
    public let uppercase: Bool
    public let showSlash: Bool
    public let tracking: CGFloat

    public init(
        fontSize: CGFloat = 30,
        uppercase: Bool = false,
        showSlash: Bool = true,
        tracking: CGFloat = -0.3
    ) {
        self.fontSize = fontSize
        self.uppercase = uppercase
        self.showSlash = showSlash
        self.tracking = tracking
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: showSlash ? max(1, fontSize * 0.04) : 0) {
            Text(uppercase ? "BRILLY" : "Brilly")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .tracking(tracking)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: 0x5EEAD4), Color(hex: 0x2DD4BF), Color(hex: 0x06B6D4)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if showSlash {
                Text("/")
                    .font(.system(size: fontSize * 0.92, weight: .heavy, design: .rounded))
                    .italic()
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x67E8F9).opacity(0.90),
                                Color.white.opacity(0.75),
                                Color(hex: 0xFDA4AF).opacity(0.90),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .padding(.horizontal, max(0.5, fontSize * 0.02))
            }

            Text(uppercase ? "DER" : "Der")
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .tracking(tracking)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: 0xFDA4AF), Color(hex: 0xFB7185), Color(hex: 0xF43F5E)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.78)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("BrillyDer")
    }
}

/// Animated brand origin wordmark that visibly mashes **`Brilliant (!!)`** and **`Blunder (??)`**
/// together into **`Brilly/Der`**, so first-time players instantly decode the name.
/// Respects Reduce Motion and supports tap-to-replay.
public struct BrillyOriginMorphWordmark: View {
    public let fontSize: CGFloat
    public let showOriginCaption: Bool
    public let interactiveReplay: Bool
    public let startMerged: Bool
    public let alignment: HorizontalAlignment
    public let replayTrigger: Int
    public let onReplay: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var morphNS

    private enum MorphPhase: Equatable {
        case enter
        case split
        case highlight
        case merged
    }

    @State private var phase: MorphPhase
    @State private var sparkExpanded: Bool = false
    @State private var sparkOpacity: Double = 0
    @State private var sequenceTask: Task<Void, Never>? = nil
    @State private var lastPlayedTrigger: Int = 0

    public init(
        fontSize: CGFloat = 32,
        showOriginCaption: Bool = true,
        interactiveReplay: Bool = true,
        startMerged: Bool = false,
        alignment: HorizontalAlignment = .center,
        replayTrigger: Int = 0,
        onReplay: (() -> Void)? = nil
    ) {
        self.fontSize = fontSize
        self.showOriginCaption = showOriginCaption
        self.interactiveReplay = interactiveReplay
        self.startMerged = startMerged
        self.alignment = alignment
        self.replayTrigger = replayTrigger
        self.onReplay = onReplay
        _phase = State(initialValue: startMerged ? .merged : .enter)
    }

    private var tealGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0x5EEAD4), Color(hex: 0x2DD4BF), Color(hex: 0x06B6D4)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var roseGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0xFDA4AF), Color(hex: 0xFB7185), Color(hex: 0xF43F5E)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var slashGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(hex: 0x67E8F9).opacity(0.92),
                Color.white.opacity(0.80),
                Color(hex: 0xFDA4AF).opacity(0.92),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public var body: some View {
        Group {
            if interactiveReplay {
                Button {
                    guard !reduceMotion else { return }
                    onReplay?()
                    runMorphSequence()
                } label: {
                    morphContent
                }
                .buttonStyle(.plain)
            } else {
                morphContent
            }
        }
        .onChange(of: replayTrigger) { _, newValue in
            guard newValue > lastPlayedTrigger, !reduceMotion else { return }
            lastPlayedTrigger = newValue
            runMorphSequence()
        }
        .onAppear {
            if reduceMotion {
                phase = .merged
                lastPlayedTrigger = replayTrigger
            } else if replayTrigger > lastPlayedTrigger {
                lastPlayedTrigger = replayTrigger
                runMorphSequence()
            } else if startMerged {
                phase = .merged
            } else {
                runMorphSequence()
            }
        }
        .onDisappear {
            sequenceTask?.cancel()
            sequenceTask = nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("BrillyDer — Brilliant plus Blunder")
        .accessibilityHint(interactiveReplay ? "Double tap to replay logo animation" : "")
    }

    private var morphContent: some View {
        VStack(alignment: alignment, spacing: 6) {
            ZStack(alignment: alignment == .leading ? .leading : .center) {
                // Collision spark burst when Brilliant + Blunder snap into Brilly/Der
                Circle()
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                BrillyPalette.brillyTeal,
                                Color.white,
                                BrillyPalette.blunderRose,
                                BrillyPalette.brillyTeal,
                            ],
                            center: .center
                        ),
                        lineWidth: sparkExpanded ? 1.5 : 3.5
                    )
                    .frame(width: sparkExpanded ? 88 : 18, height: sparkExpanded ? 88 : 18)
                    .opacity(sparkOpacity)
                    .blur(radius: sparkExpanded ? 2.5 : 0.5)
                    .allowsHitTesting(false)

                if phase != .merged {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("!!")
                                .font(.system(size: fontSize * 0.44, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0x22D3EE))
                                .padding(.trailing, 3)
                                .offset(y: -fontSize * 0.14)
                                .opacity(phase == .enter ? 0 : 1)

                            Text("Brill")
                                .font(.system(size: fontSize * 0.84, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(tealGradient)
                                .matchedGeometryEffect(id: "brillCore", in: morphNS, properties: .position)

                            Text("iant")
                                .font(.system(size: fontSize * 0.84, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(tealGradient)
                                .opacity(phase == .highlight ? 0.16 : 0.92)
                                .blur(radius: phase == .highlight ? 1.6 : 0)
                                .scaleEffect(phase == .highlight ? 0.90 : 1.0, anchor: .leading)
                        }
                        .offset(x: phase == .enter ? -18 : 0)
                        .opacity(phase == .enter ? 0 : 1)

                        Text("+")
                            .font(.system(size: fontSize * 0.58, weight: .bold, design: .rounded))
                            .foregroundStyle(BrillyPalette.inkSecondary.opacity(phase == .highlight ? 0.28 : 0.80))
                            .scaleEffect(phase == .highlight ? 0.8 : 1.0)
                            .opacity(phase == .enter ? 0 : 1)

                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("Blun")
                                .font(.system(size: fontSize * 0.84, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(roseGradient)
                                .opacity(phase == .highlight ? 0.16 : 0.92)
                                .blur(radius: phase == .highlight ? 1.6 : 0)
                                .scaleEffect(phase == .highlight ? 0.90 : 1.0, anchor: .trailing)

                            Text("der")
                                .font(.system(size: fontSize * 0.84, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(roseGradient)
                                .matchedGeometryEffect(id: "derCore", in: morphNS, properties: .position)

                            Text("??")
                                .font(.system(size: fontSize * 0.44, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xFB7185))
                                .padding(.leading, 3)
                                .offset(y: -fontSize * 0.14)
                                .opacity(phase == .enter ? 0 : 1)
                        }
                        .offset(x: phase == .enter ? 18 : 0)
                        .opacity(phase == .enter ? 0 : 1)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: max(1, fontSize * 0.04)) {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("Brill")
                                .font(.system(size: fontSize, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(tealGradient)
                                .matchedGeometryEffect(id: "brillCore", in: morphNS, properties: .position)
                            Text("y")
                                .font(.system(size: fontSize, weight: .black, design: .rounded))
                                .tracking(-0.3)
                                .foregroundStyle(tealGradient)
                                .transition(.scale(scale: 0.35).combined(with: .opacity))
                        }

                        Text("/")
                            .font(.system(size: fontSize * 0.92, weight: .heavy, design: .rounded))
                            .italic()
                            .foregroundStyle(slashGradient)
                            .padding(.horizontal, max(0.5, fontSize * 0.02))
                            .transition(.scale(scale: 0.25).combined(with: .opacity))

                        Text("Der")
                            .font(.system(size: fontSize, weight: .black, design: .rounded))
                            .tracking(-0.3)
                            .foregroundStyle(roseGradient)
                            .matchedGeometryEffect(id: "derCore", in: morphNS, properties: .position)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                }
            }
            .frame(height: fontSize * 1.35)

            if showOriginCaption {
                HStack(spacing: 6) {
                    Text("Brilliant !!")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                    Text("+")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkSecondary.opacity(0.65))
                    Text("Blunder ??")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.blunderRose)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.06))
                        .overlay(
                            Capsule().strokeBorder(
                                LinearGradient(
                                    colors: [BrillyPalette.brillyTeal.opacity(0.35), BrillyPalette.blunderRose.opacity(0.35)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                lineWidth: 0.8
                            )
                        )
                )
                .opacity(phase == .merged ? 1 : 0)
                .scaleEffect(phase == .merged ? 1 : 0.9)
                .animation(.snappy(duration: 0.35), value: phase)
            }
        }
        .contentShape(Rectangle())
    }

    private func runMorphSequence() {
        sequenceTask?.cancel()
        sparkExpanded = false
        sparkOpacity = 0
        phase = .enter

        sequenceTask = Task { @MainActor in
            // 1. Slide in "!! Brilliant  +  Blunder ??" cleanly
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.50, dampingFraction: 0.82)) {
                phase = .split
            }

            // 2. Hold so the reader comfortably sees "Brilliant !!" + "Blunder ??"
            try? await Task.sleep(for: .milliseconds(1250))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.50)) {
                phase = .highlight
            }

            // 3. Snap "Brill" + "y" + "/" + "Der" together with a luminous dual-tone spark pulse
            try? await Task.sleep(for: .milliseconds(680))
            guard !Task.isCancelled else { return }
            sparkExpanded = false
            sparkOpacity = 0.90
            withAnimation(.spring(response: 0.52, dampingFraction: 0.72)) {
                phase = .merged
            }
            withAnimation(.easeOut(duration: 0.58)) {
                sparkExpanded = true
                sparkOpacity = 0
            }
        }
    }
}

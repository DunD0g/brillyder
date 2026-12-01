import SwiftUI
import BrillyDerCore

/// First-install 4-step Guided Setup & Welcome Tour shown once on fresh install
/// (and re-openable anytime from Settings -> Quick Start & Theme Guide).
public struct BrillyWelcomeGuideSheet: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var page: Int = 0
    @State private var lichessInput: String = ""
    @State private var chessComInput: String = ""
    @State private var initialLichess: String = ""
    @State private var initialChessCom: String = ""
    @State private var previewMoveTick: Int = 0
    @State private var previewBoardTheme: BoardThemeID? = nil
    @State private var lockedHintMessage: String? = nil
    @State private var previewBannerEvent: CelebrationEvent? = nil

    private static let totalPages = 4
    private static let previewBaseBoard: ChessBoard = (try? ChessBoard(fen: "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQK2R w KQkq - 0 1")) ?? ChessBoard()

    public init() {}

    private var activePreviewTheme: BoardThemeID {
        previewBoardTheme ?? store.effectiveBoardTheme
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                CosmicVoidBackdrop(style: store.surfaceStyle)

                VStack(spacing: 0) {
                    // Compact 4-step progress bar
                    HStack(spacing: 6) {
                        ForEach(0..<Self.totalPages, id: \.self) { idx in
                            Capsule()
                                .fill(idx <= page ? BrillyPalette.brillyTeal : Color.white.opacity(0.16))
                                .frame(height: 4)
                                .animation(.snappy(duration: 0.25), value: page)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 14) {
                                Color.clear
                                    .frame(height: 0)
                                    .id("setup-top")

                                switch page {
                                case 0:
                                    welcomeOverviewPage
                                case 1:
                                    tailorExperiencePage
                                case 2:
                                    boardAndAppearancePage
                                default:
                                    quickSetupPage
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 10)
                            .padding(.bottom, 16)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: page) { _, _ in
                            withAnimation(.snappy(duration: 0.2)) {
                                proxy.scrollTo("setup-top", anchor: .top)
                            }
                        }
                    }

                    // Bottom Navigation Bar
                    HStack(spacing: 10) {
                        if page > 0 {
                            Button {
                                withAnimation(.snappy(duration: 0.25)) {
                                    lockedHintMessage = nil
                                    page -= 1
                                }
                                store.triggerHaptic(.move)
                            } label: {
                                Text("Back")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .padding(.horizontal, 18)
                                    .frame(height: 48)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.08)))
                                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                        }

                        Button {
                            if page < Self.totalPages - 1 {
                                withAnimation(.snappy(duration: 0.25)) {
                                    lockedHintMessage = nil
                                    page += 1
                                }
                                store.triggerHaptic(.move)
                            } else {
                                finishAndSyncIfEntered()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(primaryButtonTitle)
                                    .font(.headline.weight(.bold))
                                Image(systemName: page < Self.totalPages - 1 ? "arrow.right" : "checkmark")
                                    .font(.subheadline.weight(.bold))
                            }
                            .foregroundStyle(BrillyPalette.voidBg)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(
                                    LinearGradient(
                                        colors: [BrillyPalette.brillyTeal, Color(hex: 0x06B6D4)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            )
                            .brillySheen(cornerRadius: 14)
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(BrillyPressScaleStyle())
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(Color(hex: 0x090E1A).opacity(0.92).ignoresSafeArea(edges: .bottom))
                }
            }
            .navigationTitle(pageTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                if store.hasCompletedOnboarding {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            store.completeOnboarding(applyDefaultTab: true, forceSwitchTab: true)
                            dismiss()
                        }
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .fontWeight(.semibold)
                    }
                } else {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Skip") {
                            store.completeOnboarding()
                            dismiss()
                        }
                        .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                }
            }
            .onAppear {
                lichessInput = store.lichessUsername
                chessComInput = store.chessComUsername
                initialLichess = store.lichessUsername.trimmingCharacters(in: .whitespacesAndNewlines)
                initialChessCom = store.chessComUsername.trimmingCharacters(in: .whitespacesAndNewlines)
                previewBoardTheme = store.effectiveBoardTheme
                refreshPreviewBanner()
            }
            .onChange(of: store.calloutStyle) { _, _ in
                refreshPreviewBanner()
            }
            .onChange(of: store.vibeMode) { _, _ in
                refreshPreviewBanner()
            }
            .onChange(of: store.effectiveEmojiPack) { _, _ in
                refreshPreviewBanner()
            }
            .onChange(of: store.surfaceStyle) { _, _ in
                store.triggerHaptic(.move)
            }
        }
    }

    private func refreshPreviewBanner() {
        previewBannerEvent = CelebrationEvent(
            kind: .brilliant,
            vibe: store.vibeMode,
            calloutStyle: store.calloutStyle,
            emojiPack: store.effectiveEmojiPack
        )
    }

    private var pageTitle: String {
        switch page {
        case 0: return "Welcome"
        case 1: return "Your Style"
        case 2: return "Board & Look"
        default: return "Accounts & Start"
        }
    }

    private var primaryButtonTitle: String {
        switch page {
        case 0: return "Personalize Setup"
        case 1: return "Next: Choose Board"
        case 2: return "Next: Connect Accounts"
        default:
            let cleanLichess = lichessInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanChessCom = chessComInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasAnyHandle = !cleanLichess.isEmpty || !cleanChessCom.isEmpty
            let handlesChanged = cleanLichess != initialLichess || cleanChessCom != initialChessCom
            if store.hasCompletedOnboarding {
                return (handlesChanged && hasAnyHandle) ? "Save & Sync" : "Save Settings"
            }
            return hasAnyHandle ? "Sync & Start" : "Start Exploring"
        }
    }

    // MARK: - Step 1: Plain-English Welcome & FSRS Explainer

    private var welcomeOverviewPage: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    BrillyLogoMark(size: 52, circular: true)
                    ZStack {
                        Circle()
                            .fill(BrillyPalette.brillyTeal.opacity(0.16))
                            .frame(width: 52, height: 52)
                            .overlay(Circle().strokeBorder(BrillyPalette.brillyTeal.opacity(0.35), lineWidth: 1))
                        BrillyGemIcon(size: 26, color: BrillyPalette.brillyTeal)
                    }
                }

                BrillyOriginMorphWordmark(fontSize: 32, showOriginCaption: true, interactiveReplay: true)

                Text("Your private, offline chess coach — built to turn your real games and openings into quick daily practice.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BrillyPalette.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 2)

            VStack(spacing: 10) {
                guideCard(
                    icon: "sparkles",
                    tint: BrillyPalette.brillyTeal,
                    title: "Spot Brilliant Moves (!!) & Blunders (??)",
                    detail: "Sync your public Lichess or Chess.com games — or paste any PGN — and review every move 100% offline with a built-in grandmaster chess engine."
                )
                .brillyStaggeredAppear(index: 0)
                guideCard(
                    icon: "brain.head.profile",
                    tint: BrillyPalette.warpPurpleText,
                    title: "Smart Flashcards (What is FSRS?)",
                    detail: "FSRS is a smart memory timer (spaced repetition). Instead of memorizing moves by brute force, it quizzes you on an opening move right before you're about to forget it — in 10 minutes a day."
                )
                .brillyStaggeredAppear(index: 1)
                guideCard(
                    icon: "book.closed.fill",
                    tint: BrillyPalette.goldAmber,
                    title: "Learn Openings, Fix Blunders & Spar Bots",
                    detail: store.hasProAccess
                        ? "Your own game mistakes automatically become quick puzzles, and all \(store.starterCourses.count) opening courses let you walk through ideas, drill lines, or practice playing them against bots (400–3500 Elo)."
                        : "Your own game mistakes automatically become quick puzzles, and free starter opening courses (plus all \(store.starterCourses.count) courses in Pro) let you walk through ideas, drill lines, or practice against bots (400–3500 Elo)."
                )
                .brillyStaggeredAppear(index: 2)
            }
        }
    }

    // MARK: - Step 2: 2 Quick Questions That Tailor the UI + Badge Aesthetic

    private var tailorExperiencePage: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Question 1: Layout Simplicity vs Full Cockpit
            VStack(alignment: .leading, spacing: 9) {
                Text("1. HOW WOULD YOU LIKE THE APP LAID OUT?")
                    .font(.caption2.weight(.black))
                    .tracking(0.9)
                    .foregroundStyle(BrillyPalette.brillyTeal)

                layoutChoiceRow(
                    mode: .simple,
                    badge: "BEGINNER FRIENDLY",
                    icon: "leaf.fill",
                    title: "Simple & Guided",
                    subtitle: "Clean, uncluttered screens with plain chess labels focused on Daily Practice, Game Review & Openings."
                )

                layoutChoiceRow(
                    mode: .full,
                    badge: nil,
                    icon: "slider.horizontal.3",
                    title: "Full Training Cockpit",
                    subtitle: "Unlocks all 5 training labs (Cycles, Conversion, Endgames, Vision) and full advanced charts immediately."
                )
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            // Question 2: Primary Focus -> sets default launch tab
            VStack(alignment: .leading, spacing: 9) {
                Text("2. WHAT DO YOU WANT TO FOCUS ON FIRST?")
                    .font(.caption2.weight(.black))
                    .tracking(0.9)
                    .foregroundStyle(BrillyPalette.brillyTeal)

                HStack(spacing: 8) {
                    focusPill(tab: .train, icon: "heart.text.square.fill", title: "Daily\nPractice")
                    focusPill(tab: .games, icon: "list.bullet.rectangle.portrait.fill", title: "Review\nGames")
                    focusPill(tab: .openings, icon: "book.closed.fill", title: "Learn\nOpenings")
                }

                Text("You can always switch tabs or change this anytime in Settings.")
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary)
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            // Badge & Callout Aesthetic (Classic Diamond Default!)
            VStack(alignment: .leading, spacing: 9) {
                Text("MOVE CALLOUT STYLE")
                    .font(.caption2.weight(.black))
                    .tracking(0.9)
                    .foregroundStyle(BrillyPalette.brillyTeal)

                mascotOptionRow(
                    style: .standard,
                    badge: "DEFAULT",
                    title: "Classic Diamond",
                    subtitle: "Clean teal diamond icon & crisp tournament chess callouts"
                ) {
                    ZStack {
                        Circle()
                            .fill(BrillyPalette.brillyTeal.opacity(0.18))
                            .frame(width: 42, height: 42)
                        BrillyGemIcon(size: 22, color: BrillyPalette.brillyTeal)
                    }
                }

                mascotOptionRow(
                    style: .brillyDer,
                    badge: nil,
                    title: "Emoji Badges (\(store.effectiveEmojiPack.pairLabel))",
                    subtitle: "Playful emoji reactions shouting \"Very nice, Brilly!!\" & \"Blun-DER!!\""
                ) {
                    BrillyGhibliBuddyView(mood: .brilliant, size: 42, emojiPack: store.effectiveEmojiPack)
                }

                if store.calloutStyle == .brillyDer {
                    HStack(spacing: 8) {
                        ForEach(BrillyEmojiPack.allCases) { pack in
                            let unlocked = store.isEmojiPackUnlocked(pack)
                            let selected = store.effectiveEmojiPack == pack
                            Button {
                                if !unlocked {
                                    lockedHintMessage = "\(pack.pairLabel) is a Pro Emoji Pack — unlock anytime in Settings."
                                    store.triggerHaptic(.move)
                                    return
                                }
                                lockedHintMessage = nil
                                withAnimation(.snappy(duration: 0.2)) {
                                    store.emojiPack = pack
                                }
                                store.triggerHaptic(.move)
                            } label: {
                                HStack(spacing: 3) {
                                    Text(pack.pairLabel)
                                        .font(.subheadline)
                                    if !unlocked {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundStyle(BrillyPalette.warpPurpleText)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(Color.white.opacity(selected ? 0.14 : 0.05))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(selected ? BrillyPalette.brillyTeal : Color.white.opacity(0.08), lineWidth: 1.2)
                                        )
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                        }
                    }

                    if let msg = lockedHintMessage {
                        Label(msg, systemImage: "crown.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BrillyPalette.warpPurpleText)
                    }
                }

                mascotOptionRow(
                    style: .cosmicAlien,
                    badge: nil,
                    title: "Alien UFO",
                    subtitle: "Retro cosmic UFO saucer with fun space-probe alerts"
                ) {
                    BrillyAlienUFOView(mood: .brilliant, size: 42, showBeam: false)
                }

                // Live Preview Toast (stable across unrelated toggles)
                if let event = previewBannerEvent {
                    AlienCelebrationBanner(
                        event: event,
                        surfaceStyle: store.surfaceStyle,
                        onDismiss: {}
                    )
                    .allowsHitTesting(false)
                }
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)
        }
    }

    // MARK: - Step 3: Live Board Preview (Fixed Sizing + Live Preview for ALL 10 Themes!)

    private var boardAndAppearancePage: some View {
        @Bindable var bindableStore = store
        let shownTheme = activePreviewTheme
        let isPreviewingLocked = !store.isBoardThemeUnlocked(shownTheme)
        let turnStr = previewMoveTick.isMultiple(of: 2) ? "w" : "b"
        let moveNum = 1 + previewMoveTick / 2
        let previewFen = "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQK2R \(turnStr) KQkq - 0 \(moveNum)"
        let previewBoard = (try? ChessBoard(fen: previewFen)) ?? Self.previewBaseBoard

        return VStack(alignment: .leading, spacing: 14) {
            // Live Mini-Board Preview (exact 204x204 fixedSize so coordinates & pieces always render crisply!)
            VStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text("LIVE BOARD PREVIEW")
                        .font(.caption2.weight(.bold))
                        .tracking(1.0)
                        .foregroundStyle(BrillyPalette.brillyTeal)
                    Spacer()
                    if shownTheme == .prismChaos {
                        if isPreviewingLocked {
                            Label("Pro", systemImage: "lock.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(BrillyPalette.warpPurpleText)
                        }
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                previewMoveTick += 1
                            }
                            store.triggerHaptic(.move)
                        } label: {
                            Label("Shift Color", systemImage: "sparkles")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(BrillyPalette.brillyTeal))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    } else if isPreviewingLocked {
                        Label("\(shownTheme.title) · Pro Preview", systemImage: "lock.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(BrillyPalette.warpPurpleText)
                    } else {
                        Text(shownTheme.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                }

                InteractiveChessBoardView(
                    board: previewBoard,
                    orientation: .white,
                    theme: shownTheme,
                    surfaceStyle: store.surfaceStyle,
                    interactive: false,
                    lastMove: (Square(unchecked: 5), Square(unchecked: 26)),
                    fixedSize: BrillyLayoutMetrics.isShortScreen ? 176 : 204
                )
                .environment(\.brillyPieceSet, store.effectivePieceSet)
                .environment(\.brillyShowCoordinates, store.showBoardCoordinates)
                .id("setup-board-\(shownTheme.rawValue)-\(store.effectivePieceSet.rawValue)")
            }
            .frame(maxWidth: .infinity)
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 20)

            // All 10 Board Themes in a balanced 5x2 grid — tapping ANY theme previews it live!
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("BOARD THEME")
                        .font(.caption2.weight(.bold))
                        .tracking(1.0)
                        .foregroundStyle(BrillyPalette.brillyTeal)
                    Spacer()
                    if !store.hasProAccess {
                        Text("4 Free · Tap any to preview")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(BrillyPalette.warpPurpleText)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(BoardThemeID.allCases) { theme in
                        let unlocked = store.isBoardThemeUnlocked(theme)
                        let isPreviewed = shownTheme == theme
                        let isSavedSelection = store.effectiveBoardTheme == theme
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                previewBoardTheme = theme
                                if unlocked {
                                    store.boardTheme = theme
                                    lockedHintMessage = nil
                                } else {
                                    lockedHintMessage = "Previewing \(theme.title) (Pro theme) — your board stays \(store.effectiveBoardTheme.title) until you unlock Pro in Settings."
                                }
                            }
                            store.triggerHaptic(.move)
                        } label: {
                            HStack(spacing: 8) {
                                HStack(spacing: 0) {
                                    theme.lightSquare.frame(width: 14, height: 22)
                                    theme.darkSquare.frame(width: 14, height: 22)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                                Text(theme.title)
                                    .font(.caption.weight(isPreviewed ? .bold : .semibold))
                                    .foregroundStyle(isPreviewed ? (unlocked ? BrillyPalette.brillyTeal : BrillyPalette.warpPurpleText) : BrillyPalette.inkPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                if !unlocked {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(BrillyPalette.warpPurpleText)
                                } else if isSavedSelection {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(BrillyPalette.brillyTeal)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(isPreviewed ? 0.12 : 0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(
                                                isPreviewed ? (unlocked ? BrillyPalette.brillyTeal : BrillyPalette.warpPurpleText) : Color.white.opacity(0.08),
                                                lineWidth: isPreviewed ? 1.4 : 1
                                            )
                                    )
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if isPreviewingLocked {
                    Label("Previewing \(shownTheme.title) (Pro theme) — your board stays \(store.effectiveBoardTheme.title) until you unlock Pro in Settings.", systemImage: "crown.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BrillyPalette.warpPurpleText)
                }
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            // UI Surface Picker
            VStack(alignment: .leading, spacing: 8) {
                Text("APP SURFACE STYLE")
                    .font(.caption2.weight(.bold))
                    .tracking(1.0)
                    .foregroundStyle(BrillyPalette.brillyTeal)
                Picker("UI Surface", selection: $bindableStore.surfaceStyle) {
                    ForEach(SurfaceStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Text(store.surfaceStyle.subtitle)
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary)
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)
        }
    }

    // MARK: - Step 4: Optional Accounts & Analysis Speed

    private var quickSetupPage: some View {
        @Bindable var bindableStore = store
        return VStack(spacing: 14) {
            // Dual Chess Accounts (optional)
            VStack(alignment: .leading, spacing: 10) {
                Text("CONNECT YOUR CHESS GAMES (OPTIONAL)")
                    .font(.caption2.weight(.bold))
                    .tracking(1.0)
                    .foregroundStyle(BrillyPalette.brillyTeal)

                Text("Enter your public username to pull in your recent games for instant offline review. No password or login needed.")
                    .font(.caption)
                    .foregroundStyle(BrillyPalette.inkSecondary)

                HStack(spacing: 8) {
                    Text("Lichess")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .frame(width: 72, alignment: .leading)
                    TextField("Lichess username", text: $lichessInput)
                        .textFieldStyle(.plain)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.08)))
                }

                HStack(spacing: 8) {
                    Text("Chess.com")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .frame(width: 72, alignment: .leading)
                    TextField("Chess.com username", text: $chessComInput)
                        .textFieldStyle(.plain)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        #endif
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.08)))
                }

                Text("100% private & local-first: zero servers, zero accounts, zero tracking.")
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary)
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18, tint: BrillyPalette.brillyTeal)

            // Plain-English Analysis Speed Selector
            VStack(alignment: .leading, spacing: 8) {
                Text("GAME ANALYSIS SPEED")
                    .font(.caption2.weight(.bold))
                    .tracking(1.0)
                    .foregroundStyle(BrillyPalette.brillyTeal)

                HStack(spacing: 8) {
                    let offlinePresets: [AnalysisDepthPreset] = [.fast, .balanced, .deep, .ultra]
                    let activeOfflinePreset: AnalysisDepthPreset = store.effectiveAnalysisPreset == .cloudUltra ? .ultra : store.effectiveAnalysisPreset
                    ForEach(offlinePresets) { preset in
                        let locked = preset == .ultra && !store.hasProAccess
                        let selected = activeOfflinePreset == preset
                        let friendlyNote: String = switch preset {
                        case .fast:     "Instant"
                        case .balanced: "Best"
                        case .deep:     "Thorough"
                        default:        "Max Pro"
                        }
                        Button {
                            if locked {
                                lockedHintMessage = "Ultra Offline (~3300+ Elo) is a Brilly/Der Pro engine mode — unlock anytime in Settings."
                                store.triggerHaptic(.move)
                                return
                            }
                            lockedHintMessage = nil
                            withAnimation(.snappy(duration: 0.2)) {
                                store.analysisPreset = preset
                            }
                            store.triggerHaptic(.move)
                        } label: {
                            VStack(spacing: 2) {
                                HStack(spacing: 3) {
                                    Text(preset.title)
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    if locked {
                                        Image(systemName: "lock.fill")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundStyle(BrillyPalette.warpPurpleText)
                                    }
                                }
                                Text(friendlyNote)
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .opacity(0.85)
                            }
                            .foregroundStyle(selected ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? BrillyPalette.brillyTeal : Color.white.opacity(0.06))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(selected ? BrillyPalette.brillyTeal : Color.white.opacity(0.09), lineWidth: 1)
                                    )
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(BrillyPressScaleStyle())
                    }
                }

                if let msg = lockedHintMessage {
                    Label(msg, systemImage: "crown.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BrillyPalette.warpPurpleText)
                }

                Text("Runs 100% offline on your device — Balanced gives fast, grandmaster-level move review.")
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary)
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            if store.hasProAccess {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: $bindableStore.autoSyncOnLaunch) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Auto-Sync Latest Game on Open")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.inkPrimary)
                            Text("Quietly fetches new games when you open BrillyDer")
                                .font(.caption2)
                                .foregroundStyle(BrillyPalette.inkSecondary)
                        }
                    }
                    .tint(BrillyPalette.brillyTeal)
                }
                .padding(14)
                .brillySurface(store.surfaceStyle, cornerRadius: 18)
            }
        }
    }

    // MARK: - Helpers

    private func finishAndSyncIfEntered() {
        let wasCompleted = store.hasCompletedOnboarding
        let cleanLichess = lichessInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanChessCom = chessComInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let lichessChanged = cleanLichess != initialLichess
        let chessComChanged = cleanChessCom != initialChessCom
        let handlesChanged = lichessChanged || chessComChanged
        let hasAny = !cleanLichess.isEmpty || !cleanChessCom.isEmpty

        if cleanLichess.isEmpty {
            if !initialLichess.isEmpty {
                store.clearHandle(for: .lichess)
            }
        } else if lichessChanged || !wasCompleted {
            store.lichessUsername = cleanLichess
            store.lockHandle(for: .lichess)
        }

        if cleanChessCom.isEmpty {
            if !initialChessCom.isEmpty {
                store.clearHandle(for: .chesscom)
            }
        } else if chessComChanged || !wasCompleted {
            store.chessComUsername = cleanChessCom
            store.lockHandle(for: .chesscom)
        }

        let shouldSync = hasAny && (!wasCompleted || handlesChanged)
        if shouldSync {
            if !cleanLichess.isEmpty && (cleanChessCom.isEmpty || lichessChanged) {
                store.syncPlatform = .lichess
            } else if !cleanChessCom.isEmpty {
                store.syncPlatform = .chesscom
            }
        }

        store.completeOnboarding(applyDefaultTab: true, forceSwitchTab: true)

        if shouldSync {
            Task { @MainActor in
                let syncLichess = !cleanLichess.isEmpty && (!wasCompleted || lichessChanged)
                let syncChessCom = !cleanChessCom.isEmpty && (!wasCompleted || chessComChanged)
                if syncLichess && syncChessCom {
                    store.syncPlatform = .lichess
                    await store.syncRecentGames()
                    store.syncPlatform = .chesscom
                    await store.syncRecentGames()
                    store.syncPlatform = .lichess
                } else if syncLichess {
                    store.syncPlatform = .lichess
                    await store.syncRecentGames()
                } else if syncChessCom {
                    store.syncPlatform = .chesscom
                    await store.syncRecentGames()
                }
            }
        }
        store.triggerHaptic(.success)
        dismiss()
    }

    private func guideCard(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.16)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrillyPalette.inkPrimary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(BrillyPalette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .brillySurface(store.surfaceStyle, cornerRadius: 18)
    }

    private func layoutChoiceRow(
        mode: AppExperienceMode,
        badge: String?,
        icon: String,
        title: String,
        subtitle: String
    ) -> some View {
        let selected = store.experienceMode == mode
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                store.experienceMode = mode
                if mode == .simple {
                    store.vibeMode = .classic
                }
            }
            store.triggerHaptic(.move)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(selected ? BrillyPalette.voidBg : BrillyPalette.brillyTeal)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(selected ? BrillyPalette.brillyTeal : BrillyPalette.brillyTeal.opacity(0.14)))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                        if let badge {
                            Text(badge)
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(BrillyPalette.brillyTeal))
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? BrillyPalette.brillyTeal : BrillyPalette.inkSecondary.opacity(0.6))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.11 : 0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(selected ? BrillyPalette.brillyTeal.opacity(0.75) : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(BrillyPressScaleStyle())
    }

    private func focusPill(tab: BrillyTab, icon: String, title: String) -> some View {
        let selected = store.defaultLaunchTab == tab
        return Button {
            withAnimation(.snappy(duration: 0.2)) {
                store.defaultLaunchTab = tab
            }
            store.triggerHaptic(.move)
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                Text(title)
                    .font(.caption2.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundStyle(selected ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? BrillyPalette.brillyTeal : Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(selected ? BrillyPalette.brillyTeal : Color.white.opacity(0.09), lineWidth: 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(BrillyPressScaleStyle())
    }

    private func mascotOptionRow<Mascot: View>(
        style: CalloutStyle,
        badge: String?,
        title: String,
        subtitle: String,
        @ViewBuilder mascot: () -> Mascot
    ) -> some View {
        let selected = store.calloutStyle == style
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                store.calloutStyle = style
                if style == .cosmicAlien && store.experienceMode == .full {
                    store.vibeMode = .cosmic
                } else if store.experienceMode == .simple || !store.hasCompletedOnboarding {
                    store.vibeMode = .classic
                }
            }
            store.triggerHaptic(.move)
        } label: {
            HStack(spacing: 12) {
                mascot()

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                        if let badge {
                            Text(badge)
                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(BrillyPalette.brillyTeal))
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? BrillyPalette.brillyTeal : BrillyPalette.inkSecondary.opacity(0.6))
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.11 : 0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(selected ? BrillyPalette.brillyTeal.opacity(0.75) : Color.white.opacity(0.08), lineWidth: selected ? 1.5 : 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(BrillyPressScaleStyle())
    }
}

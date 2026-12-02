import SwiftUI
import BrillyDerCore

public struct TrainLabsView: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var endgameCatNS
    @Namespace private var escapeThemeNS

    enum LabKind: String, CaseIterable {
        case endgame = "Endgames"
        case escape = "Escape"
        case vision = "Vision"
        case rush = "Rush"
    }

    @State private var activeLab: LabKind = .endgame
    @State private var selectedCategory: EndgameCategory? = nil
    @State private var activeDrill: EndgameDrill? = nil
    @State private var selectedEscapeTheme: EscapeTheme? = nil
    @State private var selectedEscapeTier: PuzzleDifficultyTier? = nil
    @State private var initializedEscapeTier: Bool = false
    @State private var activeEscape: EscapePuzzle? = nil

    public var body: some View {
        VStack(spacing: 14) {
            Picker("Lab", selection: $activeLab) {
                ForEach(LabKind.allCases, id: \.self) { k in
                    Text(k.rawValue).tag(k)
                }
            }
            .pickerStyle(.segmented)

            switch activeLab {
            case .endgame:
                endgameLabBody
            case .escape:
                neverGiveUpLabBody
            case .vision:
                BoardVisionPanel()
            case .rush:
                PuzzleRushPanel()
            }
        }
        .onAppear {
            applyPreferredEndgame()
            if !initializedEscapeTier {
                initializedEscapeTier = true
                selectedEscapeTier = store.experienceMode == .simple ? .beginner : nil
            }
        }
        .onChange(of: store.experienceMode) { _, newMode in
            selectedEscapeTier = newMode == .simple ? .beginner : nil
        }
        .onChange(of: store.preferredEndgameCategory) { _, _ in
            applyPreferredEndgame()
        }
        .sheet(item: $activeDrill) { drill in
            EndgameDrillPlaySheet(drill: drill).environment(store)
        }
        .sheet(item: $activeEscape) { puzzle in
            EscapePuzzlePlaySheet(puzzle: puzzle) { nextPuzzle in
                activeEscape = nextPuzzle
            }
            .environment(store)
        }
    }

    private func applyPreferredEndgame() {
        if let cat = store.preferredEndgameCategory {
            activeLab = .endgame
            selectedCategory = cat
            store.preferredEndgameCategory = nil
        }
    }

    private var endgameLabBody: some View {
        let combined = store.userEndgameDrills + EndgameLibrary.theoreticalDrills
        let filtered = combined.filter { selectedCategory == nil || $0.category == selectedCategory }

        return VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    catChip("All", cat: nil)
                    ForEach(EndgameCategory.allCases) { cat in
                        catChip(cat.rawValue, cat: cat)
                    }
                }
                .padding(.trailing, 14)
            }
            .brillyHorizontalScrollFade()

            LazyVStack(spacing: 10) {
                ForEach(filtered) { drill in
                    let mastered = store.masteredEndgameIds.contains(drill.id)
                    Button {
                        activeDrill = drill
                    } label: {
                        HStack(spacing: 12) {
                            InteractiveChessBoardView(
                                board: (try? ChessBoard(fen: drill.fen)) ?? ChessBoard(),
                                orientation: drill.userColor,
                                theme: store.effectiveBoardTheme,
                                surfaceStyle: store.surfaceStyle,
                                interactive: false
                            )
                            .frame(width: 66, height: 66)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(drill.category.rawValue)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(BrillyPalette.brillyTeal)
                                    Text("· \(drill.goal == .win ? "Play to Win" : "Hold Draw")")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(drill.goal == .win ? Color(hex: 0x22C55E) : BrillyPalette.goldAmber)
                                    Spacer()
                                    if mastered {
                                        Image(systemName: "checkmark.seal.fill")
                                            .foregroundStyle(BrillyPalette.brillyTeal)
                                    }
                                }
                                let displayTitle = maskedEndgameTitle(drill.title)
                                Text(displayTitle.text)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .lineLimit(1)
                                    .blur(radius: displayTitle.isBlurred ? 5 : 0)
                                Text(drill.keyIdea)
                                    .font(.caption2)
                                    .foregroundStyle(BrillyPalette.inkSecondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(12)
                        .brillySurface(store.surfaceStyle, cornerRadius: 16, interactive: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func catChip(_ label: String, cat: EndgameCategory?) -> some View {
        let sel = selectedCategory == cat
        return Button {
            withAnimation(BrillyMotion.resolve(BrillyMotion.pillSlide, reduceMotion: reduceMotion)) {
                selectedCategory = cat
            }
            store.triggerHaptic(.move)
        } label: {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(sel ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background {
                    if sel {
                        Capsule()
                            .fill(BrillyPalette.brillyTeal)
                            .matchedGeometryEffect(id: "endgameCatActive", in: endgameCatNS)
                    } else {
                        Capsule().fill(Color.white.opacity(0.08))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Never Give Up Defensive & Escape Lab (Lichess CC0 + Classic Swindles)

    private var neverGiveUpLabBody: some View {
        let all = EscapeLibrary.allPuzzles
        let tierFiltered = all.filter { selectedEscapeTier == nil || $0.tier == selectedEscapeTier }
        let filtered = tierFiltered.filter { selectedEscapeTheme == nil || $0.theme == selectedEscapeTheme }
        let solvedCount = tierFiltered.filter { store.solvedEscapeIds.contains($0.id) }.count

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Never Give Up · Escape Lab")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                    Text("Real-game multi-move defensive saves, counter-strikes & stalemate swindles (800–2400 Elo).")
                        .font(.caption2)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                }
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.goldAmber)
                    Text("\(solvedCount)/\(tierFiltered.count)")
                        .font(.caption.monospacedDigit().weight(.black))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrillyPalette.goldAmber.opacity(0.16)))
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: BrillyPalette.goldAmber)

            // Difficulty Tier Filter (auto-defaults to ≤1200 in Simple mode, All 800–2400 in Full Cockpit)
            HStack(spacing: 6) {
                escapeTierPill("All", tier: nil)
                ForEach(PuzzleDifficultyTier.allCases) { tier in
                    escapeTierPill(tier.rawValue, tier: tier)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    escapeThemeChip("All", theme: nil)
                    ForEach(EscapeTheme.allCases) { theme in
                        escapeThemeChip(theme.rawValue, theme: theme)
                    }
                }
                .padding(.trailing, 14)
            }
            .brillyHorizontalScrollFade()

            LazyVStack(spacing: 10) {
                ForEach(filtered) { puzzle in
                    let solved = store.solvedEscapeIds.contains(puzzle.id)
                    let tierTint = difficultyTint(puzzle.tier)
                    Button {
                        activeEscape = puzzle
                    } label: {
                        HStack(spacing: 12) {
                            InteractiveChessBoardView(
                                board: (try? ChessBoard(fen: puzzle.fen)) ?? ChessBoard(),
                                orientation: puzzle.userColor,
                                theme: store.effectiveBoardTheme,
                                surfaceStyle: store.surfaceStyle,
                                interactive: false
                            )
                            .frame(width: 66, height: 66)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("\(puzzle.rating)")
                                        .font(.system(size: 10, weight: .black, design: .rounded).monospacedDigit())
                                        .foregroundStyle(BrillyPalette.voidBg)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(tierTint))
                                    Label(puzzle.theme.rawValue, systemImage: puzzle.theme.badgeSymbol)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(escapeThemeTint(puzzle.theme))
                                        .lineLimit(1)
                                    Spacer(minLength: 2)
                                    if solved {
                                        Image(systemName: "star.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(BrillyPalette.goldAmber)
                                    } else {
                                        Text("\(puzzle.userMoveCount)m")
                                            .font(.caption2.monospacedDigit().weight(.bold))
                                            .foregroundStyle(BrillyPalette.inkSecondary)
                                    }
                                }
                                Text(puzzle.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .lineLimit(1)
                                Text(puzzle.coachingTip)
                                    .font(.caption2)
                                    .foregroundStyle(BrillyPalette.inkSecondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(12)
                        .brillySurface(store.surfaceStyle, cornerRadius: 16, interactive: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func escapeTierPill(_ label: String, tier: PuzzleDifficultyTier?) -> some View {
        let sel = selectedEscapeTier == tier
        let tint: Color = tier.map { difficultyTint($0) } ?? BrillyPalette.brillyTeal
        return Button {
            withAnimation(BrillyMotion.resolve(BrillyMotion.pillSlide, reduceMotion: reduceMotion)) {
                selectedEscapeTier = tier
            }
            store.triggerHaptic(.move)
        } label: {
            Text(label)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(sel ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(sel ? tint : Color.white.opacity(0.08))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func difficultyTint(_ tier: PuzzleDifficultyTier) -> Color {
        switch tier {
        case .beginner: return BrillyPalette.brillyTeal
        case .club:     return BrillyPalette.goldAmber
        case .master:   return BrillyPalette.warpPurpleText
        }
    }

    private func escapeThemeChip(_ label: String, theme: EscapeTheme?) -> some View {
        let sel = selectedEscapeTheme == theme
        return Button {
            withAnimation(BrillyMotion.resolve(BrillyMotion.pillSlide, reduceMotion: reduceMotion)) {
                selectedEscapeTheme = theme
            }
            store.triggerHaptic(.move)
        } label: {
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(sel ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background {
                    if sel {
                        Capsule()
                            .fill(BrillyPalette.goldAmber)
                            .matchedGeometryEffect(id: "escapeThemeActive", in: escapeThemeNS)
                    } else {
                        Capsule().fill(Color.white.opacity(0.08))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func escapeThemeTint(_ theme: EscapeTheme) -> Color {
        switch theme {
        case .defensiveSave:    return BrillyPalette.brillyTeal
        case .counterStrike:    return BrillyPalette.blunderRose
        case .endgameRescue:    return BrillyPalette.warpPurpleText
        case .stalemateSwindle: return BrillyPalette.goldAmber
        }
    }

    private func maskedEndgameTitle(_ rawTitle: String) -> (text: String, isBlurred: Bool) {
        guard store.effectiveCreatorNameMask != .off,
              rawTitle.hasPrefix("vs ") else {
            return (rawTitle, false)
        }
        let body = String(rawTitle.dropFirst(3))
        let parts = body.components(separatedBy: " · ")
        let rawOpp = parts.first ?? body
        let suffix = parts.count > 1 ? " · " + parts.dropFirst().joined(separator: " · ") : ""
        let masked = store.maskedPlayerName(rawOpp, opponent: nil, side: .black)
        return ("vs \(masked.text)\(suffix)", masked.isBlurred)
    }
}

// MARK: - Interactive Syzygy Endgame Drill Sheet

private struct EndgameDrillPlaySheet: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let drill: EndgameDrill

    @State private var board: ChessBoard = ChessBoard()
    @State private var lastMove: (from: Square, to: Square)? = nil
    @State private var status: String = ""
    @State private var syzygy: SyzygyProbeResult? = nil
    @State private var botThinking = false
    @State private var showHint = false
    @State private var movesPlayed = 0
    @State private var botTask: Task<Void, Never>? = nil
    @State private var probeTask: Task<Void, Never>? = nil
    @State private var generation: Int = 0
    @State private var awardedMastery: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                CosmicVoidBackdrop(style: store.surfaceStyle)

                ScrollView {
                    VStack(spacing: 14) {
                        HStack {
                            Label(drill.goal == .win ? "Goal: Win" : "Goal: Hold Draw", systemImage: "flag.checkered")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.brillyTeal)
                            Spacer()
                            if let syz = syzygy {
                                Text(syz.humanLabel)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.goldAmber)
                            }
                        }

                        let endgameHintArrows: [BoardArrow] = {
                            guard showHint, board.turn == drill.userColor, board.outcome == .ongoing else { return [] }
                            if movesPlayed == 0, let m = try? board.parseSAN(drill.firstHintSan) {
                                return [BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)]
                            }
                            if let syzUci = syzygy?.moves.first?.uci, let m = ChessMove(uci: syzUci) {
                                return [BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)]
                            }
                            return []
                        }()

                        InteractiveChessBoardView(
                            board: board,
                            orientation: drill.userColor,
                            theme: store.effectiveBoardTheme,
                            surfaceStyle: store.surfaceStyle,
                            interactive: !botThinking && board.turn == drill.userColor && board.outcome == .ongoing,
                            lastMove: lastMove,
                            arrows: endgameHintArrows
                        ) { move in
                            handleUserMove(move)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(status.isEmpty ? drill.keyIdea : status)
                                .font(.subheadline)
                                .foregroundStyle(BrillyPalette.inkPrimary)
                            if showHint {
                                Text("Key first idea: \(drill.firstHintSan)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.goldAmber)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .brillySurface(store.surfaceStyle, cornerRadius: 16)

                        HStack(spacing: 10) {
                            Button {
                                showHint = true
                            } label: {
                                Text("Hint")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.goldAmber)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.goldAmber)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())

                            Button {
                                resetDrill()
                            } label: {
                                Text("Reset")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .navigationTitle(drill.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear { resetDrill() }
            .onDisappear { cancelTasks() }
        }
    }

    private func cancelTasks() {
        generation &+= 1
        botTask?.cancel()
        botTask = nil
        probeTask?.cancel()
        probeTask = nil
        botThinking = false
    }

    private func resetDrill() {
        cancelTasks()
        board = (try? ChessBoard(fen: drill.fen)) ?? ChessBoard()
        lastMove = nil
        status = drill.keyIdea
        showHint = false
        movesPlayed = 0
        awardedMastery = false
        probeCurrent()
    }

    private func probeCurrent() {
        probeTask?.cancel()
        let gen = generation
        let fen = board.fen
        probeTask = Task {
            let res = await SyzygyClient.shared.probe(fen: fen)
            if !Task.isCancelled && self.generation == gen {
                syzygy = res
            }
        }
    }

    @discardableResult
    private func checkTerminalOutcome() -> Bool {
        switch board.outcome {
        case .checkmate(let winner):
            cancelTasks()
            if winner == drill.userColor {
                status = "Checkmate! Endgame mastered!"
                if !awardedMastery {
                    awardedMastery = true
                    store.markEndgameMastered(drill.id)
                }
            } else {
                status = "Checkmated — tap Reset to try again."
                store.triggerHaptic(.error)
            }
            return true
        case .stalemate, .insufficientMaterial, .fiftyMoveRule:
            cancelTasks()
            if drill.goal == .draw {
                status = "Draw secured! Fortress mastered!"
                if !awardedMastery {
                    awardedMastery = true
                    store.markEndgameMastered(drill.id)
                }
            } else {
                status = "Drawn — you had a win here! Tap Reset to retry."
                store.triggerHaptic(.error)
            }
            return true
        case .ongoing:
            return false
        }
    }

    private func handleUserMove(_ move: ChessMove) {
        guard (try? board.apply(move)) != nil else { return }
        lastMove = (move.from, move.to)
        movesPlayed += 1
        store.triggerHaptic(.move)

        if checkTerminalOutcome() { return }

        botTask?.cancel()
        generation &+= 1
        let gen = generation
        botThinking = true
        let fenAfterUser = board.fen

        botTask = Task {
            let probe = await SyzygyClient.shared.probe(fen: fenAfterUser)
            guard !Task.isCancelled && self.generation == gen else { return }
            self.syzygy = probe

            // After user's move, opponent is to move: `draw` or `cursed-win` (opponent's 50-move draw) means user holds the draw!
            if drill.goal == .draw && movesPlayed >= 6 && (probe?.category == "draw" || probe?.category == "cursed-win") {
                status = "Holding solid theoretical draw! Endgame fortress mastered."
                if !awardedMastery {
                    awardedMastery = true
                    store.markEndgameMastered(drill.id)
                }
            }

            if let bestSyz = probe?.moves.first, let m = ChessMove(uci: bestSyz.uci) {
                _ = try? board.apply(m)
                lastMove = (m.from, m.to)
                store.triggerHaptic(.move)
            } else if let reply = await store.computeBotReply(fen: fenAfterUser, depth: 4) {
                guard !Task.isCancelled && self.generation == gen else { return }
                _ = try? board.apply(reply)
                lastMove = (reply.from, reply.to)
                store.triggerHaptic(.move)
            }

            guard !Task.isCancelled && self.generation == gen else { return }
            botThinking = false
            if !checkTerminalOutcome() {
                probeCurrent()
            }
        }
    }
}

// MARK: - 60-Second Board Vision Coordinate Sniper

private struct BoardVisionPanel: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    @State private var isRunning = false
    @State private var orientation: PieceColor = .white
    @State private var hideCoords = true
    @State private var timeRemaining = 60
    @State private var score = 0
    @State private var mistakes = 0
    @State private var targetSquare: Square = Square(unchecked: 28) // e4
    @State private var flashColor: Color? = nil
    @State private var flashTask: Task<Void, Never>? = nil

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("60s Board Vision")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                    Text("Personal Best: \(store.boardVisionBestScore)")
                        .font(.caption)
                        .foregroundStyle(BrillyPalette.brillyTeal)
                }
                Spacer()
                if isRunning {
                    Text("\(timeRemaining)s")
                        .font(.title2.monospacedDigit().weight(.black))
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy(duration: 0.2), value: timeRemaining)
                        .foregroundStyle(timeRemaining <= 10 ? BrillyPalette.blunderRose : BrillyPalette.brillyTeal)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .brillySurface(store.surfaceStyle, cornerRadius: 16)

            // Target Prompt Banner
            HStack {
                Text(isRunning ? "TAP SQUARE" : "READY")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrillyPalette.inkSecondary)
                Spacer()
                Text(isRunning ? targetSquare.algebraic.uppercased() : "--")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(flashColor ?? BrillyPalette.brillyTeal)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.16), value: targetSquare)
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text("Score \(score)")
                        .font(.headline.monospacedDigit().weight(.bold))
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.18), value: score)
                        .foregroundStyle(BrillyPalette.inkPrimary)
                    if mistakes > 0 {
                        Text("\(mistakes) miss")
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .contentTransition(.numericText())
                            .animation(.snappy(duration: 0.18), value: mistakes)
                            .foregroundStyle(BrillyPalette.blunderRose)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: BrillyPalette.warpPurple)

            // Tappable 8x8 Coordinate Board
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let cell = side / 8.0
                VStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<8, id: \.self) { col in
                                let rank = orientation == .white ? (7 - row) : row
                                let file = orientation == .white ? col : (7 - col)
                                let sq = Square(unchecked: rank * 8 + file)
                                ZStack {
                                    sq.isLightSquare ? store.effectiveBoardTheme.lightSquare : store.effectiveBoardTheme.darkSquare
                                    if !hideCoords {
                                        Text(sq.algebraic)
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .foregroundStyle(store.effectiveBoardTheme.coordColor(isLightSquare: sq.isLightSquare))
                                    }
                                }
                                .frame(width: cell, height: cell)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    handleTap(sq)
                                }
                            }
                        }
                    }
                }
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .frame(maxWidth: .infinity)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 520)

            // Controls
            HStack(spacing: 10) {
                Button {
                    if isRunning {
                        stopGame()
                    } else {
                        startGame()
                    }
                } label: {
                    Text(isRunning ? "Stop" : "Start 60s")
                        .font(.headline)
                        .foregroundStyle(BrillyPalette.voidBg)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(isRunning ? BrillyPalette.blunderRose : BrillyPalette.brillyTeal))
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())

                Button {
                    orientation = orientation.opposite
                } label: {
                    Text(orientation == .white ? "White" : "Black")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())

                Button {
                    hideCoords.toggle()
                } label: {
                    Text(hideCoords ? "Labels Off" : "Labels On")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.warpPurple)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
            }
        }
        .task(id: isRunning) {
            guard isRunning else { return }
            while isRunning && timeRemaining > 0 && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard isRunning && !Task.isCancelled else { break }
                let isPaused = scenePhase != .active
                    || store.selectedTab != .train
                    || store.showingSettings
                    || store.showingVault
                    || store.showingProPaywall
                guard !isPaused else { continue }
                timeRemaining -= 1
                if timeRemaining == 0 {
                    stopGame()
                }
            }
        }
        .onDisappear {
            flashTask?.cancel()
            flashTask = nil
            flashColor = nil
            if isRunning {
                isRunning = false
            }
        }
    }

    private func startGame() {
        score = 0
        mistakes = 0
        timeRemaining = 60
        isRunning = true
        pickNextSquare()
    }

    private func stopGame() {
        isRunning = false
        store.recordBoardVisionScore(score)
        if scenePhase == .active && store.selectedTab == .train {
            store.triggerHaptic(.success)
        }
    }

    private func pickNextSquare() {
        var next = Square(unchecked: Int.random(in: 0..<64))
        if next == targetSquare {
            next = Square(unchecked: (next.rawValue + 17) % 64)
        }
        targetSquare = next
    }

    private func handleTap(_ sq: Square) {
        guard isRunning else { return }
        if sq == targetSquare {
            score += 1
            flashColor = Color(hex: 0x22C55E)
            store.triggerHaptic(.move)
            pickNextSquare()
        } else {
            mistakes += 1
            flashColor = BrillyPalette.blunderRose
            store.triggerHaptic(.error)
        }
        flashTask?.cancel()
        flashTask = Task {
            try? await Task.sleep(for: .milliseconds(180))
            if !Task.isCancelled {
                flashColor = nil
            }
        }
    }
}

// MARK: - Puzzle Rush (3-Min Blitz & Survival 3-Strikes)

private struct PuzzleRushPanel: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    enum RushMode: String, CaseIterable {
        case blitz = "3-Min Blitz"
        case survival = "Survival"
    }

    @State private var mode: RushMode = .blitz
    @State private var track: RushDifficultyTrack = .fullRamp
    @State private var initializedTrack: Bool = false
    @State private var running = false
    @State private var timeLeft = 180
    @State private var strikes = 0
    @State private var score = 0
    @State private var deck: [LichessTacticPuzzle] = []
    @State private var idx = 0
    @State private var stepIndex = 0
    @State private var isOpponentAnimating = false
    @State private var board = ChessBoard()
    @State private var lastMove: (from: Square, to: Square)? = nil
    @State private var feedback = "Solve real multi-move tactics as difficulty ramps up before 3 strikes!"
    @State private var replyTask: Task<Void, Never>? = nil

    private var currentPuzzle: LichessTacticPuzzle? {
        guard running, idx < deck.count else { return nil }
        return deck[idx]
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Mode", selection: $mode) {
                ForEach(RushMode.allCases, id: \.self) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .disabled(running)
            .onChange(of: mode) { _, _ in
                if !running {
                    score = 0
                    strikes = 0
                    timeLeft = 180
                    feedback = mode == .blitz
                        ? "3 minutes on the clock — 3 strikes and you're out!"
                        : "No clock — survive as far up the Elo ladder as you can!"
                }
            }

            // Difficulty Track Selector (auto-defaults to ≤1200 for Simple/Beginner, 1000–2500+ for Full Cockpit)
            Picker("Difficulty", selection: $track) {
                ForEach(RushDifficultyTrack.allCases) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .disabled(running)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode == .blitz ? "Best Blitz: \(store.puzzleRushBlitzBest)" : "Best Survival: \(store.puzzleRushSurvivalBest)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < (3 - strikes) ? "heart.fill" : "heart.slash")
                                .font(.caption)
                                .foregroundStyle(i < (3 - strikes) ? BrillyPalette.blunderRose : BrillyPalette.inkSecondary)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(max(0, 3 - strikes)) of 3 lives remaining")
                }
                Spacer()
                if let p = currentPuzzle {
                    Text("\(p.rating) Elo")
                        .font(.caption.monospacedDigit().weight(.black))
                        .foregroundStyle(p.rating <= 1200 ? BrillyPalette.brillyTeal : (p.rating <= 1700 ? BrillyPalette.goldAmber : BrillyPalette.warpPurpleText))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                Text("Score \(score)")
                    .font(.headline.monospacedDigit().weight(.black))
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.18), value: score)
                    .foregroundStyle(BrillyPalette.inkPrimary)
                if mode == .blitz && running {
                    Text("\(timeLeft / 60):\(String(format: "%02d", timeLeft % 60))")
                        .font(.headline.monospacedDigit().weight(.bold))
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy(duration: 0.2), value: timeLeft)
                        .foregroundStyle(timeLeft <= 20 ? BrillyPalette.blunderRose : BrillyPalette.brillyTeal)
                        .padding(.leading, 4)
                }
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            if let item = currentPuzzle {
                HStack {
                    Text("\(item.userColor == .white ? "White" : "Black") to move")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                    if let oppSan = item.setupMoveSan, stepIndex == 0 {
                        Text("· After \(oppSan)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                    Spacer()
                    if item.userMoveCount > 1 {
                        Text("Move \((stepIndex / 2) + 1) of \(item.userMoveCount)")
                            .font(.caption2.monospacedDigit().weight(.bold))
                            .foregroundStyle(BrillyPalette.brillyTeal)
                    }
                }
                .padding(.horizontal, 4)

                InteractiveChessBoardView(
                    board: board,
                    orientation: item.userColor,
                    theme: store.effectiveBoardTheme,
                    surfaceStyle: store.surfaceStyle,
                    interactive: !isOpponentAnimating && board.turn == item.userColor,
                    lastMove: lastMove
                ) { move in
                    handleRushMove(move, item: item)
                }
            }

            if !feedback.isEmpty {
                Text(feedback)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(running ? BrillyPalette.inkPrimary : BrillyPalette.brillyTeal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .brillySurface(store.surfaceStyle, cornerRadius: 14)
            }

            Button {
                if running { finishRun() } else { startRun() }
            } label: {
                Text(running ? "End Run" : "Start \(mode.rawValue)")
                    .font(.headline)
                    .foregroundStyle(BrillyPalette.voidBg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(running ? BrillyPalette.blunderRose : BrillyPalette.brillyTeal))
                    .contentShape(Capsule())
            }
            .buttonStyle(BrillyPressScaleStyle())
        }
        .onAppear {
            if !initializedTrack {
                initializedTrack = true
                track = store.experienceMode == .simple ? .beginner : .fullRamp
            }
        }
        .onChange(of: store.experienceMode) { _, newMode in
            if !running {
                track = newMode == .simple ? .beginner : .fullRamp
            }
        }
        .task(id: running) {
            guard running && mode == .blitz else { return }
            while running && timeLeft > 0 && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard running && !Task.isCancelled else { break }
                let isPaused = scenePhase != .active
                    || store.selectedTab != .train
                    || store.showingSettings
                    || store.showingVault
                    || store.showingProPaywall
                guard !isPaused else { continue }
                timeLeft -= 1
                if timeLeft == 0 { finishRun() }
            }
        }
        .onDisappear {
            replyTask?.cancel()
            if running && mode == .blitz {
                running = false
            }
        }
    }

    private func startRun() {
        replyTask?.cancel()
        deck = LichessPuzzlePack.buildRushDeck(track: track, mistakeDeck: store.mistakeDeck)
        idx = 0
        score = 0
        strikes = 0
        timeLeft = 180
        running = true
        feedback = track == .beginner
            ? "Beginner Rush (≤1200 Elo) — find the sharpest move!"
            : "Rating-ramped tactics — difficulty rises with every solve!"
        loadCurrentRushPuzzle()
    }

    private func loadCurrentRushPuzzle() {
        replyTask?.cancel()
        isOpponentAnimating = false
        stepIndex = 0
        guard idx < deck.count else {
            finishRun()
            return
        }
        let item = deck[idx]
        board = (try? ChessBoard(fen: item.fen)) ?? ChessBoard()
        if let setupUci = item.setupMoveUci, let m = ChessMove(uci: setupUci) {
            lastMove = (m.from, m.to)
        } else {
            lastMove = nil
        }
    }

    private func handleRushMove(_ move: ChessMove, item: LichessTacticPuzzle) {
        guard stepIndex < item.solutionUcis.count else { return }
        let expectedUci = item.solutionUcis[stepIndex]
        let expectedSan = stepIndex < item.solutionSans.count ? item.solutionSans[stepIndex] : expectedUci

        if move.uci == expectedUci {
            var nextBoard = board
            guard (try? nextBoard.apply(move)) != nil else { return }
            board = nextBoard
            lastMove = (move.from, move.to)
            stepIndex += 1

            if stepIndex >= item.solutionUcis.count {
                // Full tactical line solved!
                score += 1
                if track == .myMistakes {
                    store.markMistakeSolved(id: item.id)
                }
                feedback = "Solved! \(expectedSan) · \(item.primaryThemeLabel) (\(item.rating) Elo)"
                store.triggerHaptic(.success)
                advanceRushPuzzle()
                return
            }

            // Multi-move tactic: play opponent's forced reply and let user finish!
            let oppUci = item.solutionUcis[stepIndex]
            let oppSan = stepIndex < item.solutionSans.count ? item.solutionSans[stepIndex] : oppUci
            feedback = "Good! \(expectedSan) — opponent replies \(oppSan)…"
            store.triggerHaptic(.move)
            isOpponentAnimating = true
            replyTask?.cancel()
            replyTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled && running else { return }
                var replyBoard = board
                if let applied = try? replyBoard.apply(uci: oppUci) {
                    board = replyBoard
                    lastMove = (applied.move.from, applied.move.to)
                    stepIndex += 1
                    isOpponentAnimating = false
                    if stepIndex >= item.solutionUcis.count {
                        score += 1
                        feedback = "Solved! (\(item.rating) Elo)"
                        store.triggerHaptic(.success)
                        advanceRushPuzzle()
                    } else {
                        feedback = "Keep going — finish the combination!"
                    }
                } else {
                    isOpponentAnimating = false
                    advanceRushPuzzle()
                }
            }
        } else {
            strikes += 1
            feedback = "Strike \(strikes)/3 — best was \(expectedSan) (\(item.primaryThemeLabel), \(item.rating) Elo)"
            store.triggerHaptic(.error)
            if strikes >= 3 {
                finishRun()
                return
            }
            advanceRushPuzzle()
        }
    }

    private func advanceRushPuzzle() {
        idx = (idx + 1) % max(1, deck.count)
        loadCurrentRushPuzzle()
    }

    private func finishRun() {
        replyTask?.cancel()
        isOpponentAnimating = false
        running = false
        store.recordPuzzleRushScore(score, survival: mode == .survival)
        feedback = "Run finished! Final score: \(score) (\(track.rawValue))."
    }
}

// MARK: - Interactive "Never Give Up" Stalemate & Escape Sheet

private struct EscapePuzzlePlaySheet: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let puzzle: EscapePuzzle
    let onSelectNext: (EscapePuzzle) -> Void

    @State private var board: ChessBoard = ChessBoard()
    @State private var lastMove: (from: Square, to: Square)? = nil
    @State private var stepIndex: Int = 0
    @State private var isOpponentAnimating: Bool = false
    @State private var isSolved: Bool = false
    @State private var showHint: Bool = false
    @State private var feedback: String = ""
    @State private var feedbackIsError: Bool = false
    @State private var replyTask: Task<Void, Never>? = nil

    private var nextUnsolvedOrFollowing: EscapePuzzle? {
        let all = EscapeLibrary.allPuzzles
        guard let idx = all.firstIndex(where: { $0.id == puzzle.id }) else { return nil }
        let after = Array(all.dropFirst(idx + 1)) + Array(all.prefix(idx))
        return after.first(where: { !store.solvedEscapeIds.contains($0.id) }) ?? after.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                CosmicVoidBackdrop(style: store.surfaceStyle)

                ScrollView {
                    VStack(spacing: 14) {
                        HStack(spacing: 8) {
                            Label(puzzle.theme.rawValue, systemImage: puzzle.theme.badgeSymbol)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.goldAmber)
                            Text("\(puzzle.rating) Elo")
                                .font(.caption2.monospacedDigit().weight(.black))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(puzzle.rating <= 1200 ? BrillyPalette.brillyTeal : (puzzle.rating <= 1700 ? BrillyPalette.goldAmber : BrillyPalette.warpPurpleText)))
                            Spacer()
                            if store.solvedEscapeIds.contains(puzzle.id) || isSolved {
                                Label("Saved ★", systemImage: "star.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.brillyTeal)
                            } else {
                                Text("Move \((stepIndex / 2) + 1)/\(puzzle.userMoveCount)")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(BrillyPalette.inkSecondary)
                            }
                        }

                        let escapeHintArrows: [BoardArrow] = {
                            guard showHint, !isSolved, stepIndex < puzzle.solutionUcis.count,
                                  let m = ChessMove(uci: puzzle.solutionUcis[stepIndex]) else { return [] }
                            return [BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)]
                        }()

                        InteractiveChessBoardView(
                            board: board,
                            orientation: puzzle.userColor,
                            theme: store.effectiveBoardTheme,
                            surfaceStyle: store.surfaceStyle,
                            interactive: !isOpponentAnimating && !isSolved && board.turn == puzzle.userColor && board.outcome == .ongoing,
                            lastMove: lastMove,
                            arrows: escapeHintArrows
                        ) { move in
                            handleUserMove(move)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            if isSolved {
                                Text(puzzle.theme == .stalemateSwindle ? "Swindle Saved!! Never Give Up!" : "Escape Complete!! Clutch Defense!")
                                    .font(.headline.weight(.black))
                                    .foregroundStyle(BrillyPalette.brillyTeal)
                                Text(puzzle.coachingTip)
                                    .font(.subheadline)
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                            } else if !feedback.isEmpty {
                                Text(feedback)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(feedbackIsError ? BrillyPalette.blunderRose : BrillyPalette.brillyTeal)
                            } else {
                                Text(puzzle.setupMoveSan.map {
                                    "Opponent just played \($0). Find \(puzzle.userColor == .white ? "White" : "Black")'s \(puzzle.userMoveCount)-move defensive resource!"
                                } ?? "You're under heavy pressure — don't resign! Find the exact escape.")
                                    .font(.subheadline)
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                            }

                            if showHint && !isSolved {
                                let hintSan = stepIndex < puzzle.solutionSans.count ? puzzle.solutionSans[stepIndex] : puzzle.solutionSans.first ?? ""
                                Text("Hint: Try \(hintSan) — \(puzzle.coachingTip)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BrillyPalette.goldAmber)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .brillySurface(
                            store.surfaceStyle,
                            cornerRadius: 16,
                            tint: isSolved ? BrillyPalette.brillyTeal : (feedbackIsError ? BrillyPalette.blunderRose : nil)
                        )

                        HStack(spacing: 10) {
                            if isSolved, let next = nextUnsolvedOrFollowing {
                                Button {
                                    onSelectNext(next)
                                } label: {
                                    Label("Next Escape", systemImage: "arrow.right")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(BrillyPalette.voidBg)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                        .background(Capsule().fill(BrillyPalette.brillyTeal))
                                }
                                .buttonStyle(BrillyPressScaleStyle())
                            } else {
                                Button {
                                    showHint = true
                                    store.triggerHaptic(.move)
                                } label: {
                                    Text("Hint")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(BrillyPalette.goldAmber)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.goldAmber)
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(BrillyPressScaleStyle())
                            }

                            Button {
                                resetPuzzle()
                            } label: {
                                Text("Reset")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .navigationTitle(puzzle.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { resetPuzzle() }
            .onChange(of: puzzle.id) { _, _ in resetPuzzle() }
            .onDisappear { replyTask?.cancel() }
        }
    }

    private func resetPuzzle() {
        replyTask?.cancel()
        board = (try? ChessBoard(fen: puzzle.fen)) ?? ChessBoard()
        if let setupUci = puzzle.setupMoveUci, let m = ChessMove(uci: setupUci) {
            lastMove = (m.from, m.to)
        } else {
            lastMove = nil
        }
        stepIndex = 0
        isOpponentAnimating = false
        isSolved = false
        showHint = false
        feedback = ""
        feedbackIsError = false
    }

    private func handleUserMove(_ move: ChessMove) {
        guard stepIndex < puzzle.solutionUcis.count else { return }
        let expected = puzzle.solutionUcis[stepIndex]
        if move.uci == expected {
            var nextBoard = board
            guard (try? nextBoard.apply(move)) != nil else { return }
            board = nextBoard
            lastMove = (move.from, move.to)
            feedbackIsError = false
            stepIndex += 1
            store.triggerHaptic(.move)

            // Check if this completed the puzzle (e.g. 3-ply perpetual save's final check)
            if stepIndex >= puzzle.solutionUcis.count {
                completeEscape()
                return
            }

            // Auto-play the opponent's forced capture/reply
            let oppUci = puzzle.solutionUcis[stepIndex]
            let oppSan = stepIndex < puzzle.solutionSans.count ? puzzle.solutionSans[stepIndex] : oppUci
            feedback = "Opponent replies \(oppSan)…"
            isOpponentAnimating = true
            replyTask?.cancel()
            replyTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                guard !Task.isCancelled else { return }
                var replyBoard = board
                if let applied = try? replyBoard.apply(uci: oppUci) {
                    board = replyBoard
                    lastMove = (applied.move.from, applied.move.to)
                    stepIndex += 1
                    isOpponentAnimating = false
                    if stepIndex >= puzzle.solutionUcis.count {
                        completeEscape()
                    } else {
                        feedback = "Great find! Now play move \((stepIndex / 2) + 1) of \(puzzle.userMoveCount)."
                    }
                } else {
                    isOpponentAnimating = false
                }
            }
        } else {
            feedbackIsError = true
            feedback = puzzle.theme == .stalemateSwindle
                ? "Not quite — look for a forcing check or sacrifice that traps your king in stalemate!"
                : "Not quite — look closely at the opponent's threat and find the sharpest defensive move!"
            store.triggerHaptic(.error)
        }
    }

    private func completeEscape() {
        isSolved = true
        isOpponentAnimating = false
        feedbackIsError = false
        store.markEscapeSolved(puzzle.id)
    }
}

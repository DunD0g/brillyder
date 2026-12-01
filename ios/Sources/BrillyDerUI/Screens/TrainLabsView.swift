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
        .onAppear { applyPreferredEndgame() }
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

    // MARK: - Never Give Up Stalemate & Escape Lab

    private var neverGiveUpLabBody: some View {
        let all = EscapeLibrary.allPuzzles
        let filtered = all.filter { selectedEscapeTheme == nil || $0.theme == selectedEscapeTheme }
        let solvedCount = all.filter { store.solvedEscapeIds.contains($0.id) }.count

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Never Give Up · Escape Lab")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                    Text("Find desperado stalemate sacs & clutch perpetual checks from dead-lost positions.")
                        .font(.caption2)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                }
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.goldAmber)
                    Text("\(solvedCount)/\(all.count)")
                        .font(.caption.monospacedDigit().weight(.black))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrillyPalette.goldAmber.opacity(0.16)))
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: BrillyPalette.goldAmber)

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
                                    Label(puzzle.theme.rawValue, systemImage: puzzle.theme.badgeSymbol)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(escapeThemeTint(puzzle.theme))
                                    Text("· \(puzzle.userColor == .white ? "White" : "Black") to save")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(BrillyPalette.inkSecondary)
                                    Spacer()
                                    if solved {
                                        Image(systemName: "star.fill")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(BrillyPalette.goldAmber)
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
        case .stalemateSac: return BrillyPalette.brillyTeal
        case .desperadoRook: return BrillyPalette.warpPurpleText
        case .perpetualSave: return BrillyPalette.goldAmber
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

    private struct RushItem: Identifiable {
        let id: String
        let fen: String
        let orientation: PieceColor
        let expectedUci: String
        let expectedSan: String
        let subtitle: String
    }

    @State private var mode: RushMode = .blitz
    @State private var running = false
    @State private var timeLeft = 180
    @State private var strikes = 0
    @State private var score = 0
    @State private var deck: [RushItem] = []
    @State private var idx = 0
    @State private var board = ChessBoard()
    @State private var feedback = "Solve as many tactics as you can before 3 strikes!"

    var body: some View {
        VStack(spacing: 14) {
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
                        : "No clock — survive as long as you can with 3 strikes!"
                }
            }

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
                        .padding(.leading, 8)
                }
            }
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 18)

            if running && idx < deck.count {
                let item = deck[idx]
                InteractiveChessBoardView(
                    board: board,
                    orientation: item.orientation,
                    theme: store.effectiveBoardTheme,
                    surfaceStyle: store.surfaceStyle
                ) { move in
                    if move.uci == item.expectedUci {
                        score += 1
                        feedback = "Hit! \(item.expectedSan)"
                        store.triggerHaptic(.success)
                    } else {
                        strikes += 1
                        feedback = "Strike \(strikes)/3 — best was \(item.expectedSan)"
                        store.triggerHaptic(.error)
                        if strikes >= 3 {
                            finishRun()
                            return
                        }
                    }
                    idx = (idx + 1) % max(1, deck.count)
                    board = (try? ChessBoard(fen: deck[idx].fen)) ?? ChessBoard()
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
            if running && mode == .blitz {
                running = false
            }
        }
    }

    private func startRun() {
        var items: [RushItem] = store.mistakeDeck.shuffled().map {
            let orient = (try? ChessBoard(fen: $0.fen))?.turn ?? $0.playerColor
            return RushItem(id: $0.id, fen: $0.fen, orientation: orient, expectedUci: $0.bestMoveUci, expectedSan: $0.bestMoveSan, subtitle: $0.openingName)
        }
        for fb in DailyCoachPlanner.fallbackGravityFlashes {
            items.append(RushItem(id: fb.id, fen: fb.fen, orientation: fb.orientation, expectedUci: fb.expectedUci, expectedSan: fb.expectedSan, subtitle: fb.subtitle))
        }
        deck = items
        idx = 0
        score = 0
        strikes = 0
        timeLeft = 180
        running = true
        feedback = "Find the winning move fast!"
        if let first = deck.first {
            board = (try? ChessBoard(fen: first.fen)) ?? ChessBoard()
        }
    }

    private func finishRun() {
        running = false
        store.recordPuzzleRushScore(score, survival: mode == .survival)
        feedback = "Run finished! Final score: \(score)."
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
                        HStack {
                            Label(puzzle.theme.rawValue, systemImage: puzzle.theme.badgeSymbol)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.goldAmber)
                            Spacer()
                            if store.solvedEscapeIds.contains(puzzle.id) || isSolved {
                                Label("Saved ★", systemImage: "star.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.brillyTeal)
                            } else {
                                Text("\(puzzle.userColor == .white ? "White" : "Black") to save the draw")
                                    .font(.caption.weight(.semibold))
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
                                Text(puzzle.theme == .perpetualSave ? "Perpetual Saved!! Never Give Up!" : "Stalemate Saved!! Never Give Up!")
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
                                Text("You're down heavy material — don't resign! Find the forcing escape.")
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
        lastMove = nil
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
            feedback = "Opponent is forced to play \(oppSan)…"
            isOpponentAnimating = true
            replyTask?.cancel()
            replyTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(420))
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
                        feedback = "Nice! Now deliver the follow-up check to seal the perpetual."
                    }
                } else {
                    isOpponentAnimating = false
                }
            }
        } else {
            feedbackIsError = true
            feedback = "Not quite — look for a forcing check or sacrifice that traps your own king in stalemate!"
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

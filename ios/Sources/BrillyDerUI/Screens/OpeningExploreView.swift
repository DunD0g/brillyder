import SwiftUI
import BrillyDerCore
#if canImport(UIKit)
import UIKit
#endif

/// Interactive Opening Line Explorer & Sideline Coach powered by Renegade NNUE (~3300+ Elo) + Lichess Cloud SF16.
/// Supports two seamless modes:
/// 1) **Free Explore**: Step along any course line, branch into sidelines/traps freely, tap book/trap/NNUE moves.
/// 2) **Coach vs Lines**: The coach plays opponent book lines, tricky sidelines, or top NNUE replies while grading
///    every move live with instant Retry & Refutation coaching.
struct OpeningExploreView: View {
    enum ExploreMode: String, CaseIterable, Identifiable {
        case free = "Free Explore"
        case coach = "Coach vs Lines"
        var id: String { rawValue }
    }

    private struct ExploreStep: Identifiable {
        let id: Int // 0 = start position, 1..N = ply
        let fen: String
        let san: String?
        let uci: String?
        let movePair: (Square, Square)?
        let wasBook: Bool
    }

    @Environment(BrillyAppStore.self) private var store

    let course: OpeningCourse
    @Binding var selectedLineIndex: Int
    @Binding var seedMoves: [String]?
    @Binding var seedOrientation: PieceColor?
    let isActiveTab: Bool
    let recallProvider: (OpeningLine) -> (recallPct: Int, reviewedCount: Int, dueCount: Int)

    @State private var mode: ExploreMode = .free
    @State private var opponentStyle: OpeningCoachOpponentStyle = .bookAndSidelines
    @State private var dummyAnyLine: Bool = false

    @State private var orientation: PieceColor = .white
    @State private var board: ChessBoard = ChessBoard()
    @State private var history: [ExploreStep] = []
    @State private var cursor: Int = 0

    // Engine & Coach State
    @State private var currentEval: EngineEval? = nil
    @State private var evalSource: ExploreEngineSource = .renegadeNNUE
    @State private var isRefiningEval: Bool = false
    @State private var evalTask: Task<Void, Never>? = nil
    @State private var evalGeneration: Int = 0

    @State private var coachTask: Task<Void, Never>? = nil
    @State private var coachGeneration: Int = 0
    @State private var isCoachThinking: Bool = false
    @State private var coachStatusLine: String? = nil
    @State private var moveFeedback: ExploreMoveFeedback? = nil
    @State private var awaitingMistakeDecision: Bool = false
    @State private var hintArrow: BoardArrow? = nil
    @State private var showEngineLinesInCoach: Bool = false
    @State private var sharpMovesCount: Int = 0
    @State private var gradedMovesCount: Int = 0
    @State private var coachSeedCounter: Int = 1

    private var activeLine: OpeningLine? {
        guard !course.lines.isEmpty else { return nil }
        return course.lines[max(0, min(selectedLineIndex, course.lines.count - 1))]
    }

    private var playedSans: [String] {
        guard cursor > 0 && cursor < history.count else { return [] }
        return history[1...cursor].compactMap(\.san)
    }

    private var positionContext: ExplorerPositionContext {
        OpeningExplorerCoach.analyzeContext(
            course: course,
            selectedLineId: activeLine?.id,
            playedSans: playedSans,
            board: board
        )
    }

    private var lastMovePair: (from: Square, to: Square)? {
        guard cursor >= 0 && cursor < history.count,
              let pair = history[cursor].movePair else { return nil }
        return (from: pair.0, to: pair.1)
    }

    private var boardArrows: [BoardArrow] {
        var arrows: [BoardArrow] = []
        if let hint = hintArrow {
            arrows.append(hint)
        }
        if awaitingMistakeDecision, let bestUci = moveFeedback?.bestMoveUci, let m = ChessMove(uci: bestUci) {
            arrows.append(BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best))
            return arrows
        }
        if mode == .free {
            if let trap = positionContext.triggeredTrap, let firstPunish = trap.punishmentLine.first {
                var tmp = board
                if let applied = try? tmp.apply(san: firstPunish) {
                    arrows.append(BoardArrow(from: applied.move.from.algebraic, to: applied.move.to.algebraic, color: .threat))
                }
            }
            if let uci = currentEval?.bestMoveUci, let m = ChessMove(uci: uci) {
                arrows.append(BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best))
            } else if let annArrows = positionContext.activeAnnotation?.arrows {
                arrows.append(contentsOf: annArrows)
            }
        }
        return arrows
    }

    private var boardInteractive: Bool {
        guard board.outcome == .ongoing else { return false }
        if mode == .free { return true }
        return !isCoachThinking && !awaitingMistakeDecision && board.turn == orientation
    }

    var body: some View {
        VStack(spacing: 12) {
            // 1. Variation Switcher
            if !course.lines.isEmpty {
                OpeningVariationSwitcherBar(
                    course: course,
                    selectedLineIndex: $selectedLineIndex,
                    includeAnyOption: false,
                    sparAnyLine: $dummyAnyLine,
                    surfaceStyle: store.surfaceStyle,
                    recallProvider: recallProvider
                ) {
                    loadSelectedLine(toEnd: true)
                    store.triggerHaptic(.move)
                }
            }

            // 2. Mode Picker: Free Explore vs Coach vs Lines
            Picker("Explore Mode", selection: $mode) {
                ForEach(ExploreMode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: mode) { _, newMode in
                cancelCoachTask()
                awaitingMistakeDecision = false
                hintArrow = nil
                moveFeedback = nil
                coachStatusLine = nil
                if newMode == .coach {
                    sharpMovesCount = 0
                    gradedMovesCount = 0
                    if board.outcome == .ongoing && board.turn != orientation {
                        triggerCoachOpponentReply()
                    }
                }
                store.triggerHaptic(.move)
            }

            // 2b. Coach Opponent Style Selector (when in Coach vs Lines mode)
            if mode == .coach {
                coachModeControlStrip
            }

            // 3. Eval Bar
            if let ev = currentEval {
                EvalBarView(score: ev.score, orientation: orientation)
            }

            // 4. Interactive Board
            InteractiveChessBoardView(
                board: board,
                orientation: orientation,
                theme: store.effectiveBoardTheme,
                surfaceStyle: store.surfaceStyle,
                interactive: boardInteractive,
                lastMove: lastMovePair,
                arrows: boardArrows,
                highlights: mode == .free ? (positionContext.activeAnnotation?.highlights ?? []) : []
            ) { move in
                handleBoardMove(move)
            }

            // 5. Explored Move Strip (tap any move to jump directly to that ply)
            if history.count > 1 {
                exploredMoveStrip
            }

            // 6. Compact Navigation & Quick Actions Row
            navigationControlBar

            // 7. Live Coach Feedback / Repertoire Plan / Trap Alert Card
            coachIntelligenceCard

            // 8. Repertoire Book Moves, Traps & Counter-Lines Chips (in Free Explore or when peeking)
            if mode == .free {
                repertoireAndSidelinesCard
            }

            // 9. Strong NNUE / Cloud SF16 MultiPV Card
            if mode == .free || showEngineLinesInCoach {
                engineLinesCard
            } else {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        showEngineLinesInCoach = true
                    }
                    store.triggerHaptic(.move)
                } label: {
                    Label("Peek NNUE / Cloud SF16 Lines", systemImage: "eye.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .brillySurface(store.surfaceStyle, cornerRadius: 14, interactive: true)
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            if history.isEmpty {
                orientation = seedOrientation ?? course.side.pieceColor
                if let customMoves = seedMoves {
                    loadMoves(customMoves)
                    seedMoves = nil
                    seedOrientation = nil
                } else {
                    loadSelectedLine(toEnd: true)
                }
            }
        }
        .onChange(of: seedMoves) { _, newMoves in
            if let moves = newMoves {
                orientation = seedOrientation ?? course.side.pieceColor
                loadMoves(moves)
                seedMoves = nil
                seedOrientation = nil
            }
        }
        .onChange(of: isActiveTab) { _, active in
            if !active {
                cancelAllTasks()
            } else if !history.isEmpty && currentEval == nil {
                evaluateCurrentPosition(deepBoost: false)
            }
        }
        .onDisappear {
            cancelAllTasks()
        }
    }

    // MARK: - Subviews

    private var coachModeControlStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(OpeningCoachOpponentStyle.allCases) { style in
                    let sel = opponentStyle == style
                    Button {
                        opponentStyle = style
                        store.triggerHaptic(.move)
                    } label: {
                        Text(style.rawValue)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(sel ? BrillyPalette.voidBg : BrillyPalette.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(sel ? BrillyPalette.warpPurple : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Text(opponentStyle.subtitle)
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary)
                    .lineLimit(2)
                Spacer(minLength: 4)
                if gradedMovesCount > 0 {
                    Text("\(sharpMovesCount)/\(gradedMovesCount) sharp")
                        .font(.caption2.monospacedDigit().weight(.black))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(BrillyPalette.brillyTeal.opacity(0.16)))
                }
            }
        }
        .padding(12)
        .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: BrillyPalette.warpPurple)
    }

    private var exploredMoveStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(1..<history.count, id: \.self) { idx in
                        let step = history[idx]
                        let isActive = idx == cursor
                        let moveNum = (idx + 1) / 2
                        let prefix = idx.isMultiple(of: 2) ? "\(moveNum)..." : "\(moveNum)."
                        let label = "\(prefix) \(step.san ?? "")"
                        let pillFill: Color = isActive
                            ? (step.wasBook ? BrillyPalette.brillyTeal : BrillyPalette.warpPurple)
                            : Color.white.opacity(step.wasBook ? 0.10 : 0.06)

                        Button {
                            jumpToStep(idx)
                        } label: {
                            Text(label)
                                .font(.caption2.monospaced().weight(isActive ? .black : .semibold))
                                .foregroundStyle(isActive ? BrillyPalette.voidBg : (step.wasBook ? BrillyPalette.inkPrimary : BrillyPalette.warpPurpleText))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(pillFill))
                        }
                        .buttonStyle(.plain)
                        .id(idx)
                    }
                }
                .padding(.horizontal, 4)
            }
            .brillyHorizontalScrollFade()
            .onChange(of: cursor) { _, newCursor in
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(newCursor, anchor: .center)
                }
            }
        }
    }

    private var navigationControlBar: some View {
        let canUndo = cursor > 0
        let canRedo = cursor + 1 < history.count
        return HStack(spacing: 8) {
            Button {
                let stepBack = (mode == .coach && !awaitingMistakeDecision && cursor >= 2 && board.turn == orientation) ? 2 : 1
                jumpToStep(max(0, cursor - stepBack))
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(canUndo ? BrillyPalette.inkPrimary : BrillyPalette.inkSecondary.opacity(0.35))
                    .frame(width: 42, height: 38)
                    .brillySurface(store.surfaceStyle, cornerRadius: 12, interactive: canUndo)
            }
            .buttonStyle(BrillyPressScaleStyle())
            .disabled(!canUndo)
            .accessibilityLabel("Previous move")

            Button {
                jumpToStep(cursor + 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(canRedo ? BrillyPalette.inkPrimary : BrillyPalette.inkSecondary.opacity(0.35))
                    .frame(width: 42, height: 38)
                    .brillySurface(store.surfaceStyle, cornerRadius: 12, interactive: canRedo)
            }
            .buttonStyle(BrillyPressScaleStyle())
            .disabled(!canRedo)
            .accessibilityLabel("Next move")

            Button {
                loadSelectedLine(toEnd: false)
                store.triggerHaptic(.move)
            } label: {
                Text("Move 1")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .brillySurface(store.surfaceStyle, cornerRadius: 12, interactive: true)
            }
            .buttonStyle(BrillyPressScaleStyle())

            if mode == .coach {
                Button {
                    requestCoachHint()
                } label: {
                    Label("Hint", systemImage: "lightbulb.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.voidBg)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BrillyPalette.goldAmber))
                }
                .buttonStyle(BrillyPressScaleStyle())
                .disabled(!boardInteractive)
                .opacity(boardInteractive ? 1.0 : 0.45)
            } else {
                Button {
                    loadSelectedLine(toEnd: true)
                    store.triggerHaptic(.move)
                } label: {
                    Text("End of Line")
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .brillySurface(store.surfaceStyle, cornerRadius: 12, tint: BrillyPalette.brillyTeal, interactive: true)
                }
                .buttonStyle(BrillyPressScaleStyle())
            }

            Button {
                orientation = orientation.opposite
                store.triggerHaptic(.move)
                if mode == .coach && !awaitingMistakeDecision && board.outcome == .ongoing && board.turn != orientation {
                    triggerCoachOpponentReply()
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .frame(width: 40, height: 38)
                    .brillySurface(store.surfaceStyle, cornerRadius: 12, interactive: true)
            }
            .buttonStyle(BrillyPressScaleStyle())
            .accessibilityLabel("Flip board")
        }
    }

    private var coachIntelligenceCard: some View {
        let ctx = positionContext
        let tint: Color = {
            if let fb = moveFeedback {
                switch fb.kind {
                case .book, .best: return BrillyPalette.brillyTeal
                case .good: return Color(hex: 0x22C55E)
                case .inaccuracy: return BrillyPalette.goldAmber
                case .mistake, .blunder, .trap: return BrillyPalette.blunderRose
                }
            }
            if ctx.triggeredTrap != nil { return BrillyPalette.blunderRose }
            return ctx.inRepertoire ? BrillyPalette.brillyTeal : BrillyPalette.warpPurple
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(ctx.triggeredTrap != nil ? "TRAP TRIGGERED" : (ctx.inRepertoire ? "IN REPERTOIRE" : "SIDELINE EXPLORATION"))
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundStyle(BrillyPalette.voidBg)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(tint))

                if let coachLine = coachStatusLine {
                    Text(coachLine)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .lineLimit(1)
                } else if let firstLine = ctx.matchingLineTitles.first {
                    Text(firstLine)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if isCoachThinking {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(BrillyPalette.warpPurpleText)
                }
            }

            if let fb = moveFeedback {
                Text(fb.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(tint)
                Text(fb.detail)
                    .font(.caption)
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if awaitingMistakeDecision {
                    HStack(spacing: 8) {
                        Button {
                            retryLastUserMove()
                        } label: {
                            Label("Retry Move", systemImage: "arrow.uturn.backward")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(BrillyPalette.brillyTeal))
                        }
                        .buttonStyle(BrillyPressScaleStyle())

                        Button {
                            awaitingMistakeDecision = false
                            if board.outcome == .ongoing && board.turn != orientation {
                                triggerCoachOpponentReply()
                            }
                        } label: {
                            Text("Play Anyway")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.inkPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(Color.white.opacity(0.10)))
                        }
                        .buttonStyle(BrillyPressScaleStyle())
                    }
                    .padding(.top, 2)
                }
            } else if let trap = ctx.triggeredTrap {
                Text("Trap Alert: \(trap.playedSan)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrillyPalette.blunderRose)
                Text(trap.reason)
                    .font(.caption)
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let ann = ctx.activeAnnotation {
                Text(ann.plan)
                    .font(.subheadline)
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if store.vibeMode == .cosmic, let cue = ann.cosmicCue {
                    Text(cue)
                        .font(.caption.italic())
                        .foregroundStyle(BrillyPalette.brillyTeal)
                }
            } else if board.outcome != .ongoing {
                Text(outcomeLabel)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BrillyPalette.goldAmber)
            } else {
                Text(mode == .coach
                     ? "Your turn as \(orientation.displayName). Play your repertoire move or respond sharply to sidelines!"
                     : "Make any move on the board to test sidelines, traps, and ~3300 NNUE continuations.")
                    .font(.caption)
                    .foregroundStyle(BrillyPalette.inkSecondary)
            }

            // 1-tap Punishment button when a known trap was just played!
            if let trap = ctx.triggeredTrap, let firstPunish = trap.punishmentLine.first {
                Button {
                    var tmp = board
                    if let applied = try? tmp.apply(san: firstPunish) {
                        awaitingMistakeDecision = false
                        applyMove(applied.move, fromUser: false, silentCoach: true)
                    }
                } label: {
                    Label("Play Punishment: \(trap.punishmentLine.prefix(3).joined(separator: " "))", systemImage: "bolt.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.voidBg)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(BrillyPalette.blunderRose))
                }
                .buttonStyle(BrillyPressScaleStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: tint)
    }

    @ViewBuilder
    private var repertoireAndSidelinesCard: some View {
        let ctx = positionContext
        let hasAny = !ctx.nextBookMoves.isEmpty || !ctx.trapsAtPosition.isEmpty || !ctx.matchingCounterMoves.isEmpty
        if hasAny {
            VStack(alignment: .leading, spacing: 10) {
                if !ctx.nextBookMoves.isEmpty {
                    Text("REPERTOIRE BOOK MOVES")
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(BrillyPalette.brillyTeal)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ctx.nextBookMoves) { bm in
                                Button {
                                    if let m = ChessMove(uci: bm.uci) {
                                        applyMove(m, fromUser: true)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 4) {
                                            Text(bm.san)
                                                .font(.caption.monospaced().weight(.black))
                                                .foregroundStyle(bm.isCurrentLine ? BrillyPalette.voidBg : BrillyPalette.brillyTeal)
                                            if bm.isCurrentLine {
                                                Image(systemName: "star.fill")
                                                    .font(.system(size: 8))
                                                    .foregroundStyle(BrillyPalette.voidBg)
                                            }
                                        }
                                        Text(bm.lineTitles.first ?? "Line")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(bm.isCurrentLine ? BrillyPalette.voidBg.opacity(0.85) : BrillyPalette.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(bm.isCurrentLine ? BrillyPalette.brillyTeal : BrillyPalette.brillyTeal.opacity(0.14))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .brillyHorizontalScrollFade()
                }

                if !ctx.matchingCounterMoves.isEmpty {
                    Text("OPPONENT COUNTER-WEAPONS")
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(BrillyPalette.warpPurpleText)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ctx.matchingCounterMoves, id: \.uci) { cm in
                                Button {
                                    if let m = ChessMove(uci: cm.uci) {
                                        applyMove(m, fromUser: true)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(cm.san)
                                            .font(.caption.monospaced().weight(.black))
                                            .foregroundStyle(BrillyPalette.warpPurpleText)
                                        Text(cm.title)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(BrillyPalette.inkSecondary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(BrillyPalette.warpPurple.opacity(0.18))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .brillyHorizontalScrollFade()
                }

                if !ctx.trapsAtPosition.isEmpty {
                    Text("TEST COMMON TRAPS & MISTAKES")
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.8)
                        .foregroundStyle(BrillyPalette.blunderRose)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ctx.trapsAtPosition) { trap in
                                Button {
                                    if let m = ChessMove(uci: trap.uci) {
                                        applyMove(m, fromUser: true)
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.caption2)
                                        Text("Test \(trap.playedSan)?")
                                            .font(.caption.monospaced().weight(.bold))
                                    }
                                    .foregroundStyle(BrillyPalette.blunderRose)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(BrillyPalette.blunderRose.opacity(0.16))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .brillyHorizontalScrollFade()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .brillySurface(store.surfaceStyle, cornerRadius: 16)
        }
    }

    private var engineLinesCard: some View {
        let sourceTint = evalSource == .cloudSF16 ? BrillyPalette.warpPurpleText : BrillyPalette.brillyTeal
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let ev = currentEval {
                    Text("\(evalSource.rawValue) · D\(ev.depth)")
                        .font(.caption2.monospacedDigit().weight(.black))
                        .foregroundStyle(BrillyPalette.voidBg)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(sourceTint))

                    Text(ev.score.display)
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                } else {
                    Text("Renegade NNUE + Cloud SF16")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                }

                if isRefiningEval {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(BrillyPalette.brillyTeal)
                }

                Spacer(minLength: 4)

                Button {
                    evaluateCurrentPosition(deepBoost: true)
                    store.triggerHaptic(.move)
                } label: {
                    Label("D22", systemImage: "sparkles")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.warpPurpleText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(BrillyPalette.warpPurple.opacity(0.18)))
                }
                .buttonStyle(.plain)
                .disabled(isRefiningEval)

                if mode == .coach {
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            showEngineLinesInCoach = false
                        }
                    } label: {
                        Text("Hide")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let ev = currentEval {
                ForEach(Array(ev.lines.prefix(3).enumerated()), id: \.offset) { idx, line in
                    let pv = ChessMath.uciLineToSAN(fen: board.fen, uciMoves: line.pv, maxMoves: 6)
                    Button {
                        if let firstUci = line.pv.first, let move = ChessMove(uci: firstUci) {
                            if mode == .free {
                                applyMove(move, fromUser: true)
                            } else if boardInteractive {
                                handleBoardMove(move)
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("#\(idx + 1)")
                                .font(.caption2.monospacedDigit().weight(.black))
                                .foregroundStyle(idx == 0 ? BrillyPalette.brillyTeal : BrillyPalette.inkSecondary)
                            Text(line.score.display)
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(BrillyPalette.inkPrimary)
                                .frame(width: 48, alignment: .leading)
                            Text(pv.joined(separator: " "))
                                .font(.caption.monospaced())
                                .foregroundStyle(BrillyPalette.inkSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Text("Tap any line to play it on the board.")
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.inkSecondary.opacity(0.8))
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(BrillyPalette.brillyTeal)
                    Text("Calculating top lines…")
                        .font(.caption)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .brillySurface(store.surfaceStyle, cornerRadius: 16)
    }

    private var outcomeLabel: String {
        switch board.outcome {
        case .ongoing: return ""
        case .checkmate(let winner): return "Checkmate — \(winner.displayName) wins!"
        case .stalemate: return "Draw by stalemate."
        case .insufficientMaterial: return "Draw by insufficient material."
        case .fiftyMoveRule: return "Draw by 50-move rule."
        }
    }

    // MARK: - Actions & Engine Orchestration

    private func loadSelectedLine(toEnd: Bool) {
        let moves = toEnd ? (activeLine?.moves ?? []) : []
        orientation = course.side.pieceColor
        loadMoves(moves)
    }

    private func loadMoves(_ sanMoves: [String]) {
        cancelAllTasks()
        awaitingMistakeDecision = false
        hintArrow = nil
        moveFeedback = nil
        coachStatusLine = nil

        var b = ChessBoard()
        var steps: [ExploreStep] = [
            ExploreStep(id: 0, fen: b.fen, san: nil, uci: nil, movePair: nil, wasBook: true)
        ]
        for (idx, rawSan) in sanMoves.enumerated() {
            if let applied = try? b.apply(san: rawSan) {
                steps.append(ExploreStep(
                    id: idx + 1,
                    fen: b.fen,
                    san: applied.san,
                    uci: applied.move.uci,
                    movePair: (applied.move.from, applied.move.to),
                    wasBook: true
                ))
            } else {
                break
            }
        }

        board = b
        history = steps
        cursor = steps.count - 1
        currentEval = nil
        evaluateCurrentPosition(deepBoost: false)

        if mode == .coach && board.outcome == .ongoing && board.turn != orientation {
            triggerCoachOpponentReply()
        }
    }

    private func jumpToStep(_ index: Int) {
        guard index >= 0 && index < history.count,
              let b = try? ChessBoard(fen: history[index].fen) else { return }
        cancelAllTasks()
        awaitingMistakeDecision = false
        hintArrow = nil
        moveFeedback = nil
        coachStatusLine = nil
        board = b
        cursor = index
        currentEval = nil
        store.triggerHaptic(.move)
        evaluateCurrentPosition(deepBoost: false)
    }

    private func handleBoardMove(_ move: ChessMove) {
        applyMove(move, fromUser: true)
    }

    private func applyMove(_ move: ChessMove, fromUser: Bool, silentCoach: Bool = false) {
        let beforeFen = board.fen
        let moverColor = board.turn
        let beforeEval = currentEval
        let preContext = positionContext

        guard let applied = try? board.apply(move) else { return }

        // Check if this move stayed in our course repertoire
        let cleanedSan = OpeningExplorerCoach.cleanSAN(applied.san)
        let matchingBook = preContext.nextBookMoves.first { OpeningExplorerCoach.cleanSAN($0.san) == cleanedSan }
        let wasBook = matchingBook != nil

        if cursor + 1 < history.count {
            history = Array(history.prefix(cursor + 1))
        }
        history.append(ExploreStep(
            id: history.count,
            fen: board.fen,
            san: applied.san,
            uci: applied.move.uci,
            movePair: (applied.move.from, applied.move.to),
            wasBook: wasBook
        ))
        cursor = history.count - 1
        hintArrow = nil
        store.triggerHaptic(board.isInCheck() ? .success : .move)

        let postContext = positionContext
        let triggeredTrap = postContext.triggeredTrap

        if fromUser {
            // Immediate feedback if Book or Known Trap; otherwise grade live as soon as NNUE evaluates
            if wasBook || triggeredTrap != nil {
                let immediate = OpeningExplorerCoach.gradePlayedMove(
                    playedSan: applied.san,
                    playedUci: applied.move.uci,
                    moverColor: moverColor,
                    beforeFen: beforeFen,
                    beforeEval: beforeEval,
                    afterEval: nil,
                    wasRepertoireMove: wasBook,
                    repertoirePlan: matchingBook?.plan ?? postContext.activeAnnotation?.plan,
                    triggeredTrap: triggeredTrap
                )
                moveFeedback = immediate
                if mode == .coach {
                    gradedMovesCount += 1
                    if immediate.kind == .trap {
                        awaitingMistakeDecision = true
                        store.triggerHaptic(.error)
                        evaluateCurrentPosition(deepBoost: false)
                        return
                    } else {
                        sharpMovesCount += 1
                    }
                }
            } else {
                moveFeedback = nil
            }

            if mode == .coach && !silentCoach && board.outcome == .ongoing {
                gradeAndRespondInCoachMode(
                    playedSan: applied.san,
                    playedUci: applied.move.uci,
                    moverColor: moverColor,
                    beforeFen: beforeFen,
                    beforeEval: beforeEval,
                    wasBook: wasBook,
                    repertoirePlan: matchingBook?.plan ?? postContext.activeAnnotation?.plan,
                    triggeredTrap: triggeredTrap
                )
                return
            }

            evaluateCurrentPosition(
                deepBoost: false,
                gradeMove: (wasBook || triggeredTrap != nil) ? nil : (applied.san, applied.move.uci, moverColor, beforeFen, beforeEval)
            )
        } else {
            evaluateCurrentPosition(deepBoost: false)
        }
    }

    private func gradeAndRespondInCoachMode(
        playedSan: String,
        playedUci: String,
        moverColor: PieceColor,
        beforeFen: String,
        beforeEval: EngineEval?,
        wasBook: Bool,
        repertoirePlan: String?,
        triggeredTrap: ExplorerTrapOption?
    ) {
        cancelCoachTask()
        coachGeneration &+= 1
        let gen = coachGeneration
        let fenAfter = board.fen
        isCoachThinking = true

        coachTask = Task { @MainActor in
            defer {
                if self.coachGeneration == gen {
                    self.isCoachThinking = false
                }
            }

            // Ensure we have both pre-move and post-move NNUE evals if user moved off-book
            var resolvedBefore = beforeEval
            if !wasBook && resolvedBefore == nil {
                resolvedBefore = (await store.computeExploreHintEval(fen: beforeFen, multiPV: 2))?.eval
            }
            guard !Task.isCancelled && self.coachGeneration == gen else { return }

            let afterSnap = await store.computeExploreHintEval(fen: fenAfter, multiPV: 3)
            guard !Task.isCancelled && self.coachGeneration == gen else { return }

            if let afterSnap {
                self.currentEval = afterSnap.eval
                self.evalSource = afterSnap.source
                self.isRefiningEval = false
            }

            if !wasBook {
                let fb = OpeningExplorerCoach.gradePlayedMove(
                    playedSan: playedSan,
                    playedUci: playedUci,
                    moverColor: moverColor,
                    beforeFen: beforeFen,
                    beforeEval: resolvedBefore,
                    afterEval: afterSnap?.eval,
                    wasRepertoireMove: false,
                    repertoirePlan: repertoirePlan,
                    triggeredTrap: triggeredTrap
                )
                self.moveFeedback = fb
                self.gradedMovesCount += 1
                if fb.isMistakeOrWorse {
                    self.awaitingMistakeDecision = true
                    self.store.triggerHaptic(.error)
                    return
                } else {
                    self.sharpMovesCount += 1
                }
            }

            // Opponent's turn: choose Book / Sideline / NNUE challenge!
            guard self.board.outcome == .ongoing && self.board.turn != self.orientation else { return }
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled && self.coachGeneration == gen else { return }

            self.coachSeedCounter &+= 1
            let ctx = self.positionContext
            if let choice = OpeningExplorerCoach.chooseCoachOpponentReply(
                style: self.opponentStyle,
                context: ctx,
                engineEval: afterSnap?.eval ?? self.currentEval,
                board: self.board,
                seed: self.coachSeedCounter + self.cursor * 7
            ) {
                self.coachStatusLine = choice.reason
                self.applyMove(choice.move, fromUser: false)
            }
        }
    }

    private func triggerCoachOpponentReply() {
        cancelCoachTask()
        coachGeneration &+= 1
        let gen = coachGeneration
        let fenNow = board.fen
        isCoachThinking = true

        coachTask = Task { @MainActor in
            defer {
                if self.coachGeneration == gen {
                    self.isCoachThinking = false
                }
            }
            let snap = await store.computeExploreHintEval(fen: fenNow, multiPV: 3)
            guard !Task.isCancelled && self.coachGeneration == gen else { return }
            if let snap {
                self.currentEval = snap.eval
                self.evalSource = snap.source
            }
            self.coachSeedCounter &+= 1
            if let choice = OpeningExplorerCoach.chooseCoachOpponentReply(
                style: self.opponentStyle,
                context: self.positionContext,
                engineEval: snap?.eval ?? self.currentEval,
                board: self.board,
                seed: self.coachSeedCounter + self.cursor * 7
            ) {
                self.coachStatusLine = choice.reason
                self.applyMove(choice.move, fromUser: false)
            }
        }
    }

    private func retryLastUserMove() {
        guard cursor > 0 else { return }
        awaitingMistakeDecision = false
        jumpToStep(cursor - 1)
    }

    private func requestCoachHint() {
        guard boardInteractive else { return }
        let ctx = positionContext
        if let book = ctx.nextBookMoves.first, let m = ChessMove(uci: book.uci) {
            hintArrow = BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)
            let planText = book.plan ?? "Matches \(book.lineTitles.first ?? course.name)."
            moveFeedback = ExploreMoveFeedback(
                kind: .book,
                headline: "Book Hint · Play \(book.san)",
                detail: planText,
                bestMoveSan: book.san,
                bestMoveUci: book.uci
            )
            store.triggerHaptic(.move)
            return
        }

        if let ev = currentEval, let m = ChessMove(uci: ev.bestMoveUci) {
            let san = ChessMath.uciLineToSAN(fen: board.fen, uciMoves: [m.uci], maxMoves: 1).first ?? m.uci
            hintArrow = BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)
            moveFeedback = ExploreMoveFeedback(
                kind: .best,
                headline: "NNUE Hint · Consider \(san) (\(ev.score.display))",
                detail: "Strongest continuation in this sideline.",
                bestMoveSan: san,
                bestMoveUci: m.uci
            )
            store.triggerHaptic(.move)
            return
        }

        let fenNow = board.fen
        Task { @MainActor in
            if let snap = await store.computeExploreHintEval(fen: fenNow, multiPV: 1),
               self.board.fen == fenNow,
               let m = ChessMove(uci: snap.eval.bestMoveUci) {
                let san = ChessMath.uciLineToSAN(fen: fenNow, uciMoves: [m.uci], maxMoves: 1).first ?? m.uci
                self.hintArrow = BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)
                self.moveFeedback = ExploreMoveFeedback(
                    kind: .best,
                    headline: "\(snap.badgeLabel) Hint · Play \(san)",
                    detail: "Top continuation in this position.",
                    bestMoveSan: san,
                    bestMoveUci: m.uci
                )
                self.store.triggerHaptic(.move)
            }
        }
    }

    private func evaluateCurrentPosition(
        deepBoost: Bool,
        gradeMove: (san: String, uci: String, color: PieceColor, beforeFen: String, beforeEval: EngineEval?)? = nil
    ) {
        evalTask?.cancel()
        evalGeneration &+= 1
        let gen = evalGeneration
        let fen = board.fen
        isRefiningEval = true

        evalTask = Task { @MainActor in
            defer {
                if self.evalGeneration == gen {
                    self.isRefiningEval = false
                }
            }
            await store.evaluateExplorePosition(fen: fen, multiPV: 3, deepBoost: deepBoost) { snapshot in
                guard !Task.isCancelled, self.evalGeneration == gen else { return }
                self.currentEval = snapshot.eval
                self.evalSource = snapshot.source
                self.isRefiningEval = snapshot.isRefining
                if let g = gradeMove, let pre = g.beforeEval {
                    self.moveFeedback = OpeningExplorerCoach.gradePlayedMove(
                        playedSan: g.san,
                        playedUci: g.uci,
                        moverColor: g.color,
                        beforeFen: g.beforeFen,
                        beforeEval: pre,
                        afterEval: snapshot.eval,
                        wasRepertoireMove: false,
                        repertoirePlan: nil,
                        triggeredTrap: nil
                    )
                }
            }
        }
    }

    private func cancelCoachTask() {
        coachTask?.cancel()
        coachTask = nil
        coachGeneration &+= 1
        isCoachThinking = false
    }

    private func cancelAllTasks() {
        evalTask?.cancel()
        evalTask = nil
        evalGeneration &+= 1
        isRefiningEval = false
        cancelCoachTask()
    }
}

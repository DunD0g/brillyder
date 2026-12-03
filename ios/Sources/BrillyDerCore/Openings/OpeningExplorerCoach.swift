import Foundation

// MARK: - Explore Engine Result Metadata

public enum ExploreEngineSource: String, Sendable, Equatable {
    case cloudSF16 = "Cloud SF16"
    case renegadeNNUE = "NNUE"
    case localFallback = "Fast Local"
}

public struct ExploreEvalSnapshot: Sendable {
    public let eval: EngineEval
    public let source: ExploreEngineSource
    public let isRefining: Bool

    public init(eval: EngineEval, source: ExploreEngineSource, isRefining: Bool) {
        self.eval = eval
        self.source = source
        self.isRefining = isRefining
    }

    public var badgeLabel: String {
        "\(source.rawValue) · D\(eval.depth)"
    }
}

// MARK: - Opening Explorer Coach Models

public struct ExplorerBookMove: Identifiable, Hashable, Sendable {
    public let id: String
    public let san: String
    public let uci: String
    public let lineTitles: [String]
    public let plan: String?
    public let cosmicCue: String?
    public let isCurrentLine: Bool
    public let isUserMove: Bool

    public init(
        san: String,
        uci: String,
        lineTitles: [String],
        plan: String?,
        cosmicCue: String?,
        isCurrentLine: Bool,
        isUserMove: Bool
    ) {
        self.id = "\(san)::\(uci)"
        self.san = san
        self.uci = uci
        self.lineTitles = lineTitles
        self.plan = plan
        self.cosmicCue = cosmicCue
        self.isCurrentLine = isCurrentLine
        self.isUserMove = isUserMove
    }
}

public struct ExplorerTrapOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let playedSan: String
    public let uci: String
    public let punishmentLine: [String]
    public let reason: String
    public let lineTitle: String

    public init(
        playedSan: String,
        uci: String,
        punishmentLine: [String],
        reason: String,
        lineTitle: String
    ) {
        self.id = "\(playedSan)::\(lineTitle)"
        self.playedSan = playedSan
        self.uci = uci
        self.punishmentLine = punishmentLine
        self.reason = reason
        self.lineTitle = lineTitle
    }
}

public struct ExplorerPositionContext: Sendable {
    public let inRepertoire: Bool
    public let matchingLineTitles: [String]
    public let activeAnnotation: MoveAnnotation?
    public let nextBookMoves: [ExplorerBookMove]
    public let trapsAtPosition: [ExplorerTrapOption]
    public let triggeredTrap: ExplorerTrapOption?
    public let matchingCounterMoves: [(san: String, uci: String, title: String, keyIdea: String)]

    public init(
        inRepertoire: Bool,
        matchingLineTitles: [String],
        activeAnnotation: MoveAnnotation?,
        nextBookMoves: [ExplorerBookMove],
        trapsAtPosition: [ExplorerTrapOption],
        triggeredTrap: ExplorerTrapOption?,
        matchingCounterMoves: [(san: String, uci: String, title: String, keyIdea: String)]
    ) {
        self.inRepertoire = inRepertoire
        self.matchingLineTitles = matchingLineTitles
        self.activeAnnotation = activeAnnotation
        self.nextBookMoves = nextBookMoves
        self.trapsAtPosition = trapsAtPosition
        self.triggeredTrap = triggeredTrap
        self.matchingCounterMoves = matchingCounterMoves
    }
}

public enum ExploreMoveVerdictKind: String, Sendable, Equatable {
    case book
    case best
    case good
    case inaccuracy
    case mistake
    case blunder
    case trap
}

public struct ExploreMoveFeedback: Sendable, Equatable {
    public let kind: ExploreMoveVerdictKind
    public let headline: String
    public let detail: String
    public let bestMoveSan: String?
    public let bestMoveUci: String?
    public let punishmentLine: [String]
    public let cpLoss: Int

    public init(
        kind: ExploreMoveVerdictKind,
        headline: String,
        detail: String,
        bestMoveSan: String? = nil,
        bestMoveUci: String? = nil,
        punishmentLine: [String] = [],
        cpLoss: Int = 0
    ) {
        self.kind = kind
        self.headline = headline
        self.detail = detail
        self.bestMoveSan = bestMoveSan
        self.bestMoveUci = bestMoveUci
        self.punishmentLine = punishmentLine
        self.cpLoss = cpLoss
    }

    public var isMistakeOrWorse: Bool {
        switch kind {
        case .inaccuracy, .mistake, .blunder, .trap:
            return true
        case .book, .best, .good:
            return false
        }
    }
}

public enum OpeningCoachOpponentStyle: String, CaseIterable, Identifiable, Sendable {
    case bookAndSidelines = "Book + Sidelines"
    case strictBook = "Main Line"
    case strongEngine = "NNUE Max"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .bookAndSidelines:
            return "Mixes course lines, common sidelines & traps to test your responses"
        case .strictBook:
            return "Follows your repertoire lines strictly, then plays strong NNUE"
        case .strongEngine:
            return "Challenges you immediately with ~3300+ NNUE top moves"
        }
    }
}

// MARK: - Pure Opening Explorer Coach Service

/// Deterministic repertoire & NNUE coaching logic for interactive opening exploration.
/// Matches moves across all lines, traps, and counter-guides of an `OpeningCourse`,
/// grades user moves against both repertoire & engine eval, and picks realistic opponent sidelines.
public enum OpeningExplorerCoach {

    /// Normalizes SAN strings so check/mate markers (`+`, `#`, `!`, `?`) don't break repertoire matching.
    public static func cleanSAN(_ san: String) -> String {
        san.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "?", with: "")
    }

    /// Inspects the current move path against every line, annotation, trap, and counter-line in `course`.
    public static func analyzeContext(
        course: OpeningCourse,
        selectedLineId: String?,
        playedSans: [String],
        board: ChessBoard
    ) -> ExplorerPositionContext {
        let cleanedPath = playedSans.map(cleanSAN)
        let plyCount = cleanedPath.count
        let userColor = course.side.pieceColor
        let isUserTurn = board.turn == userColor

        var matchingTitles: [String] = []
        var activeAnnotation: MoveAnnotation? = nil

        // Map nextSAN -> aggregated book move metadata
        var nextMoveMap: [String: (uci: String, titles: [String], plan: String?, cue: String?, isCurrent: Bool)] = [:]
        var nextMoveOrder: [String] = []
        var trapsHere: [ExplorerTrapOption] = []
        var seenTrapKeys = Set<String>()
        var triggeredTrap: ExplorerTrapOption? = nil

        // Check if the LAST move played triggered a known trap from plyCount - 1
        if plyCount > 0 {
            let parentPath = Array(cleanedPath.dropLast())
            let lastPlayed = cleanedPath[plyCount - 1]
            for line in course.lines {
                guard line.moves.count >= parentPath.count else { continue }
                let lineParent = line.moves.prefix(parentPath.count).map(cleanSAN)
                guard lineParent == parentPath else { continue }
                // Trap defined on the annotation for the expected move at index `plyCount - 1`
                if let ann = line.annotations.first(where: { $0.ply == plyCount - 1 }),
                   let traps = ann.wrongMoveTraps {
                    for trap in traps where cleanSAN(trap.playedSan) == lastPlayed {
                        triggeredTrap = ExplorerTrapOption(
                            playedSan: trap.playedSan,
                            uci: "",
                            punishmentLine: trap.punishmentLine,
                            reason: trap.reason,
                            lineTitle: line.title
                        )
                        break
                    }
                }
                if triggeredTrap != nil { break }
            }
        }

        for line in course.lines {
            guard line.moves.count >= plyCount else { continue }
            let prefix = line.moves.prefix(plyCount).map(cleanSAN)
            guard prefix == cleanedPath else { continue }

            let isCurrent = (line.id == selectedLineId)
            matchingTitles.append(line.title)

            if plyCount > 0, let ann = line.annotations.first(where: { $0.ply == plyCount - 1 }) {
                if activeAnnotation == nil || isCurrent {
                    activeAnnotation = ann
                }
            }

            // Collect next book move from this line
            if plyCount < line.moves.count {
                let nextSan = line.moves[plyCount]
                let cleanedNext = cleanSAN(nextSan)
                var testBoard = board
                if let applied = try? testBoard.apply(san: nextSan) {
                    let nextAnn = line.annotations.first(where: { $0.ply == plyCount })
                    if var existing = nextMoveMap[cleanedNext] {
                        if !existing.titles.contains(line.title) {
                            existing.titles.append(line.title)
                        }
                        if isCurrent {
                            existing.isCurrent = true
                            if let p = nextAnn?.plan { existing.plan = p }
                            if let c = nextAnn?.cosmicCue { existing.cue = c }
                        }
                        nextMoveMap[cleanedNext] = existing
                    } else {
                        nextMoveOrder.append(cleanedNext)
                        nextMoveMap[cleanedNext] = (
                            uci: applied.move.uci,
                            titles: [line.title],
                            plan: nextAnn?.plan,
                            cue: nextAnn?.cosmicCue,
                            isCurrent: isCurrent
                        )
                    }
                }

                // Collect known traps at this exact ply so user can inspect/test them
                if let nextAnn = line.annotations.first(where: { $0.ply == plyCount }),
                   let traps = nextAnn.wrongMoveTraps {
                    for trap in traps {
                        let key = cleanSAN(trap.playedSan)
                        guard seenTrapKeys.insert(key).inserted else { continue }
                        var trapBoard = board
                        if let applied = try? trapBoard.apply(san: trap.playedSan) {
                            trapsHere.append(ExplorerTrapOption(
                                playedSan: applied.san,
                                uci: applied.move.uci,
                                punishmentLine: trap.punishmentLine,
                                reason: trap.reason,
                                lineTitle: line.title
                            ))
                        }
                    }
                }
            }
        }

        // Also match counter-guide lines so users can explore opponent counter-weapons
        var counterMoves: [(san: String, uci: String, title: String, keyIdea: String)] = []
        var seenCounterSans = Set<String>()
        for counter in course.counterGuide ?? [] {
            guard counter.moves.count > plyCount else { continue }
            let prefix = counter.moves.prefix(plyCount).map(cleanSAN)
            guard prefix == cleanedPath else { continue }
            let nextSan = counter.moves[plyCount]
            let key = cleanSAN(nextSan)
            guard seenCounterSans.insert(key).inserted else { continue }
            var testBoard = board
            if let applied = try? testBoard.apply(san: nextSan) {
                counterMoves.append((san: applied.san, uci: applied.move.uci, title: counter.title, keyIdea: counter.keyIdea))
            }
        }

        let bookMoves: [ExplorerBookMove] = nextMoveOrder.compactMap { key -> ExplorerBookMove? in
            guard let entry = nextMoveMap[key] else { return nil }
            // Resolve canonical SAN from the current board
            var temp = board
            let prettySan: String
            if let m = ChessMove(uci: entry.uci), let applied = try? temp.apply(m) {
                prettySan = applied.san
            } else {
                prettySan = key
            }
            return ExplorerBookMove(
                san: prettySan,
                uci: entry.uci,
                lineTitles: entry.titles,
                plan: entry.plan,
                cosmicCue: entry.cue,
                isCurrentLine: entry.isCurrent,
                isUserMove: isUserTurn
            )
        }.sorted { lhs, rhs in
            if lhs.isCurrentLine != rhs.isCurrentLine { return lhs.isCurrentLine }
            return lhs.lineTitles.count > rhs.lineTitles.count
        }

        return ExplorerPositionContext(
            inRepertoire: !matchingTitles.isEmpty,
            matchingLineTitles: matchingTitles,
            activeAnnotation: activeAnnotation,
            nextBookMoves: bookMoves,
            trapsAtPosition: trapsHere,
            triggeredTrap: triggeredTrap,
            matchingCounterMoves: counterMoves
        )
    }

    /// Grades a move just played by `moverColor` using repertoire context + pre-move & post-move NNUE evals.
    public static func gradePlayedMove(
        playedSan: String,
        playedUci: String,
        moverColor: PieceColor,
        beforeFen: String,
        beforeEval: EngineEval?,
        afterEval: EngineEval?,
        wasRepertoireMove: Bool,
        repertoirePlan: String?,
        triggeredTrap: ExplorerTrapOption?
    ) -> ExploreMoveFeedback {
        // 1. Known course trap takes top priority for instructional clarity!
        if let trap = triggeredTrap {
            let punishText = trap.punishmentLine.isEmpty
                ? trap.reason
                : "Punishment: \(trap.punishmentLine.joined(separator: " ")) — \(trap.reason)"
            return ExploreMoveFeedback(
                kind: .trap,
                headline: "Watch Out! Known Trap (\(playedSan))",
                detail: punishText,
                bestMoveSan: beforeEval.flatMap { firstSan(from: $0, fen: beforeFen) },
                bestMoveUci: beforeEval?.bestMoveUci,
                punishmentLine: trap.punishmentLine,
                cpLoss: 220
            )
        }

        let bestUci = beforeEval?.bestMoveUci
        let bestSan = beforeEval.flatMap { firstSan(from: $0, fen: beforeFen) }

        // 2. Exact repertoire book move
        if wasRepertoireMove {
            let detail = repertoirePlan ?? "Right on your opening repertoire!"
            return ExploreMoveFeedback(
                kind: .book,
                headline: "Book Move · \(playedSan)",
                detail: detail,
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: 0
            )
        }

        // 3. Evaluate centipawn swing from mover's perspective
        guard let pre = beforeEval, let post = afterEval else {
            return ExploreMoveFeedback(
                kind: .good,
                headline: "Sideline · \(playedSan)",
                detail: "Off-book exploration — checking NNUE continuations…",
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: 0
            )
        }

        let sign = moverColor == .white ? 1 : -1
        let preCp = effectiveScoreCp(pre.score) * sign
        let postCp = effectiveScoreCp(post.score) * sign
        let cpLoss = max(0, preCp - postCp)

        let playedIsEngineBest = (bestUci?.lowercased() == playedUci.lowercased())
        let evalStr = post.score.display

        if playedIsEngineBest || cpLoss <= 22 {
            return ExploreMoveFeedback(
                kind: .best,
                headline: "Top Move · \(playedSan) (\(evalStr))",
                detail: "Sharp! Matches the ~3300 NNUE top choice in this sideline.",
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: cpLoss
            )
        }

        if cpLoss <= 65 {
            let altHint = bestSan.map { " Engine slightly prefers \($0)." } ?? ""
            return ExploreMoveFeedback(
                kind: .good,
                headline: "Playable Sideline · \(playedSan) (\(evalStr))",
                detail: "Solid off-book idea.\(altHint)",
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: cpLoss
            )
        }

        let lossPawns = String(format: "%.1f", Double(cpLoss) / 100.0)
        let refutation = post.lines.first.map { ChessMath.uciLineToSAN(fen: post.fen, uciMoves: $0.pv, maxMoves: 4).joined(separator: " ") } ?? ""

        if cpLoss <= 130 {
            let better = bestSan.map { "Try \($0) instead." } ?? "There is a sharper continuation."
            return ExploreMoveFeedback(
                kind: .inaccuracy,
                headline: "Inaccuracy · \(playedSan) (-\(lossPawns))",
                detail: "\(better)\(refutation.isEmpty ? "" : " Opponent can answer with \(refutation).")",
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: cpLoss
            )
        }

        if cpLoss <= 240 {
            let better = bestSan.map { "\($0) keeps control." } ?? "Look for a stronger move."
            return ExploreMoveFeedback(
                kind: .mistake,
                headline: "Mistake · \(playedSan) (-\(lossPawns))",
                detail: "\(better)\(refutation.isEmpty ? "" : " Best reply: \(refutation).")",
                bestMoveSan: bestSan,
                bestMoveUci: bestUci,
                cpLoss: cpLoss
            )
        }

        let better = bestSan.map { "Play \($0) to stay strong." } ?? "Rewind and look for the tactical threat."
        return ExploreMoveFeedback(
            kind: .blunder,
            headline: "Blunder · \(playedSan) (-\(lossPawns))",
            detail: "\(better)\(refutation.isEmpty ? "" : " Refutation: \(refutation).")",
            bestMoveSan: bestSan,
            bestMoveUci: bestUci,
            cpLoss: cpLoss
        )
    }

    /// Selects an opponent reply in "Coach vs Lines" mode based on the user's chosen opponent style.
    /// Returns `(move, label)` where `label` explains whether the coach played book, a sideline, or top NNUE.
    public static func chooseCoachOpponentReply(
        style: OpeningCoachOpponentStyle,
        context: ExplorerPositionContext,
        engineEval: EngineEval?,
        board: ChessBoard,
        seed: Int
    ) -> (move: ChessMove, reason: String)? {
        switch style {
        case .strictBook:
            // Prefer the selected line's book move, then any course branch, then top NNUE
            if let book = context.nextBookMoves.first, let m = ChessMove(uci: book.uci) {
                return (m, "Main line (\(book.san))")
            }
            if let uci = engineEval?.bestMoveUci, let m = ChessMove(uci: uci) {
                let san = firstSan(from: engineEval, fen: board.fen) ?? uci
                return (m, "End of book · NNUE plays \(san)")
            }

        case .bookAndSidelines:
            // Mix repertoire branches, course counter-weapons, and competitive 2nd/3rd engine sidelines!
            var sidelineCandidates: [(ChessMove, String)] = []
            for counter in context.matchingCounterMoves {
                if let m = ChessMove(uci: counter.uci) {
                    sidelineCandidates.append((m, "Counter-line: \(counter.title) (\(counter.san))"))
                }
            }
            for bm in context.nextBookMoves.dropFirst() {
                if let m = ChessMove(uci: bm.uci) {
                    let title = bm.lineTitles.first ?? "Sideline"
                    sidelineCandidates.append((m, "Course sideline: \(title) (\(bm.san))"))
                }
            }
            if let ev = engineEval, ev.lines.count >= 2 {
                let bestCp = effectiveScoreCp(ev.lines[0].score)
                for line in ev.lines.dropFirst() {
                    let diff = abs(effectiveScoreCp(line.score) - bestCp)
                    // Only pick realistic sidelines within 0.9 pawns of best so the coach doesn't hang queens
                    if diff <= 90, let uci = line.pv.first, let m = ChessMove(uci: uci) {
                        let san = ChessMath.uciLineToSAN(fen: board.fen, uciMoves: [uci], maxMoves: 1).first ?? uci
                        sidelineCandidates.append((m, "Tricky sideline (\(san)) — find your best response!"))
                    }
                }
            }

            // Early in the opening (first 2 plies), stay mostly in book; after that mix ~45% sidelines
            let shouldTestSideline = !sidelineCandidates.isEmpty && (abs(seed) % 10 < 5)
            if shouldTestSideline {
                let pick = sidelineCandidates[abs(seed) % sidelineCandidates.count]
                return pick
            }
            if let book = context.nextBookMoves.first, let m = ChessMove(uci: book.uci) {
                return (m, "Course line (\(book.san))")
            }
            if let firstSideline = sidelineCandidates.first {
                return firstSideline
            }
            if let uci = engineEval?.bestMoveUci, let m = ChessMove(uci: uci) {
                let san = firstSan(from: engineEval, fen: board.fen) ?? uci
                return (m, "NNUE plays \(san)")
            }

        case .strongEngine:
            if let uci = engineEval?.bestMoveUci, let m = ChessMove(uci: uci) {
                let san = firstSan(from: engineEval, fen: board.fen) ?? uci
                return (m, "NNUE top challenge (\(san))")
            }
            if let book = context.nextBookMoves.first, let m = ChessMove(uci: book.uci) {
                return (m, "Course line (\(book.san))")
            }
        }

        // Last resort legal move fallback
        if let legal = board.legalMoves().first {
            return (legal, "Sideline move")
        }
        return nil
    }

    // MARK: - Private Helpers

    private static func effectiveScoreCp(_ score: EngineScore) -> Int {
        if let m = score.mateWhite {
            return m >= 0 ? (9000 - min(m, 50) * 10) : (-9000 + min(abs(m), 50) * 10)
        }
        return max(-4000, min(4000, score.cpWhite))
    }

    private static func firstSan(from eval: EngineEval?, fen: String) -> String? {
        guard let uci = eval?.bestMoveUci, !uci.isEmpty else { return nil }
        return ChessMath.uciLineToSAN(fen: fen, uciMoves: [uci], maxMoves: 1).first ?? uci
    }
}

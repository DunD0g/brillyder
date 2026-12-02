import Foundation

/// Elo difficulty tier used across Escape Lab, Puzzle Rush, and beginner/advanced defaults.
public enum PuzzleDifficultyTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case beginner = "≤1200"
    case club = "1200–1700"
    case master = "1700+"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .beginner: return "Beginner (≤1200)"
        case .club:     return "Club (1200–1700)"
        case .master:   return "Master (1700+)"
        }
    }

    public var badgeTitle: String {
        switch self {
        case .beginner: return "Beginner"
        case .club:     return "Club"
        case .master:   return "Master"
        }
    }

    public static func tier(for rating: Int) -> PuzzleDifficultyTier {
        if rating <= 1200 { return .beginner }
        if rating <= 1700 { return .club }
        return .master
    }
}

/// Difficulty track for Puzzle Rush & Survival.
public enum RushDifficultyTrack: String, CaseIterable, Codable, Identifiable, Sendable {
    case beginner = "≤1200"
    case fullRamp = "1000–2500+"
    case myMistakes = "My Mistakes"

    public var id: String { rawValue }
}

/// Verified real-game multi-move tactic or defensive save from Lichess's CC0 1.0 Public Domain Puzzle Database.
public struct LichessTacticPuzzle: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    /// Board FEN AFTER `setupMoveUci` (exact starting position for the player's first move).
    public let fen: String
    /// Original Lichess FEN BEFORE opponent's triggering move (optional for custom/mistake puzzles).
    public let setupFen: String?
    /// Opponent's triggering move in UCI (`lastMove` highlight when puzzle loads).
    public let setupMoveUci: String?
    public let setupMoveSan: String?
    public let userColor: PieceColor
    /// Alternating multi-move sequence starting with the player's 1st move:
    /// `[userMove1, oppReply1, userMove2, oppReply2, ...]`
    public let solutionUcis: [String]
    public let solutionSans: [String]
    public let rating: Int
    public let popularity: Int
    public let themes: [String]
    public let primaryThemeLabel: String
    public let escapeKind: String?

    public var tier: PuzzleDifficultyTier {
        PuzzleDifficultyTier.tier(for: rating)
    }

    public var userMoveCount: Int {
        (solutionUcis.count + 1) / 2
    }

    public init(
        id: String,
        fen: String,
        setupFen: String? = nil,
        setupMoveUci: String? = nil,
        setupMoveSan: String? = nil,
        userColor: PieceColor,
        solutionUcis: [String],
        solutionSans: [String],
        rating: Int,
        popularity: Int = 95,
        themes: [String] = [],
        primaryThemeLabel: String,
        escapeKind: String? = nil
    ) {
        self.id = id
        self.fen = fen
        self.setupFen = setupFen
        self.setupMoveUci = setupMoveUci
        self.setupMoveSan = setupMoveSan
        self.userColor = userColor
        self.solutionUcis = solutionUcis
        self.solutionSans = solutionSans
        self.rating = rating
        self.popularity = popularity
        self.themes = themes
        self.primaryThemeLabel = primaryThemeLabel
        self.escapeKind = escapeKind
    }
}

/// Offline loader & Elo-ramped deck builder for the bundled Lichess CC0 puzzle pack (`lichessPuzzles.json`).
public enum LichessPuzzlePack {
    private struct RawBundle: Decodable {
        let source: String
        let version: Int
        let escapePuzzles: [RawEntry]
        let rushPuzzles: [RawEntry]
    }

    private struct RawEntry: Decodable {
        let id: String
        let fen: String
        let moves: [String]
        let rating: Int
        let popularity: Int
        let themes: [String]
        let escapeKind: String?
    }

    private struct LoadedData: Sendable {
        let escapePuzzles: [LichessTacticPuzzle]
        let rushPuzzles: [LichessTacticPuzzle]
    }

    private static let cached: LoadedData = loadFromBundle()

    /// 48 curated, high-popularity multi-move real-game Escape / Defensive Save puzzles (800–2400 Elo).
    public static var escapePuzzles: [LichessTacticPuzzle] { cached.escapePuzzles }

    /// 250 curated, high-popularity real-game tactical puzzles for Puzzle Rush & Survival (700–2600 Elo).
    public static var rushPuzzles: [LichessTacticPuzzle] { cached.rushPuzzles }

    /// Builds a progressively difficulty-ramped deck for Puzzle Rush / Survival.
    /// - `.beginner`: smooth climb strictly within `≤1200` Elo (700–950 -> 951–1100 -> 1101–1200).
    /// - `.fullRamp`: full Chess.com / Lichess Puzzle Storm ramp from `800 -> 2600` Elo.
    /// - `.myMistakes`: player's own unsolved mistakes (falls back to fullRamp if empty).
    public static func buildRushDeck(
        track: RushDifficultyTrack,
        mistakeDeck: [MistakePuzzle] = []
    ) -> [LichessTacticPuzzle] {
        switch track {
        case .beginner:
            let pool = rushPuzzles.filter { $0.rating <= 1200 }
            let b1 = pool.filter { $0.rating <= 920 }.shuffled()
            let b2 = pool.filter { $0.rating > 920 && $0.rating <= 1080 }.shuffled()
            let b3 = pool.filter { $0.rating > 1080 }.shuffled()
            return b1 + b2 + b3

        case .fullRamp:
            let pool = rushPuzzles
            // Smooth rating ramp: quick warmup then steady Elo climb up to 2500+
            let bands: [(Int, Int, Int)] = [
                (0,    1000, 4),
                (1001, 1200, 5),
                (1201, 1400, 6),
                (1401, 1600, 7),
                (1601, 1800, 8),
                (1801, 2000, 8),
                (2001, 2250, 8),
                (2251, 4000, 20),
            ]
            var ordered: [LichessTacticPuzzle] = []
            var usedIds = Set<String>()
            for (lo, hi, take) in bands {
                let slice = pool.filter { $0.rating >= lo && $0.rating <= hi && !usedIds.contains($0.id) }.shuffled().prefix(take)
                for p in slice {
                    ordered.append(p)
                    usedIds.insert(p.id)
                }
            }
            // Append remaining high-rated puzzles sorted gently upward for long Survival runs
            let remainder = pool.filter { !usedIds.contains($0.id) }.sorted { $0.rating < $1.rating }
            ordered.append(contentsOf: remainder)
            return ordered

        case .myMistakes:
            let personal: [LichessTacticPuzzle] = mistakeDeck.shuffled().compactMap { m in
                guard let b = try? ChessBoard(fen: m.fen) else { return nil }
                return LichessTacticPuzzle(
                    id: m.id,
                    fen: m.fen,
                    userColor: b.turn,
                    solutionUcis: [m.bestMoveUci],
                    solutionSans: [m.bestMoveSan],
                    rating: 1200,
                    popularity: 100,
                    themes: [m.tacticalTag],
                    primaryThemeLabel: m.tacticalTag
                )
            }
            return personal.isEmpty ? buildRushDeck(track: .fullRamp) : personal
        }
    }

    private static func loadFromBundle() -> LoadedData {
        guard let url = Bundle.module.url(forResource: "lichessPuzzles", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(RawBundle.self, from: data) else {
            return LoadedData(escapePuzzles: [], rushPuzzles: [])
        }
        let esc = raw.escapePuzzles.compactMap { hydrate($0) }
        let rush = raw.rushPuzzles.compactMap { hydrate($0) }
        return LoadedData(escapePuzzles: esc, rushPuzzles: rush)
    }

    private static func hydrate(_ raw: RawEntry) -> LichessTacticPuzzle? {
        guard raw.moves.count >= 2,
              var board = try? ChessBoard(fen: raw.fen),
              let setupMove = ChessMove(uci: raw.moves[0]),
              let appliedSetup = try? board.apply(setupMove) else {
            return nil
        }

        let startFen = board.fen
        let userColor = board.turn
        var solUcis: [String] = []
        var solSans: [String] = []

        for uci in raw.moves.dropFirst() {
            guard let move = ChessMove(uci: uci),
                  let applied = try? board.apply(move) else {
                return nil
            }
            solUcis.append(move.uci)
            solSans.append(applied.san)
        }
        guard !solUcis.isEmpty else { return nil }

        return LichessTacticPuzzle(
            id: "lichess_\(raw.id)",
            fen: startFen,
            setupFen: raw.fen,
            setupMoveUci: setupMove.uci,
            setupMoveSan: appliedSetup.san,
            userColor: userColor,
            solutionUcis: solUcis,
            solutionSans: solSans,
            rating: raw.rating,
            popularity: raw.popularity,
            themes: raw.themes,
            primaryThemeLabel: humanThemeLabel(for: raw.themes, escapeKind: raw.escapeKind),
            escapeKind: raw.escapeKind
        )
    }

    public static func humanThemeLabel(for themes: [String], escapeKind: String? = nil) -> String {
        let priority: [(String, String)] = [
            ("smotheredMate", "Smothered Mate"),
            ("backRankMate", "Back-Rank Mate"),
            ("mateIn3", "Mate in 3"),
            ("mateIn2", "Mate in 2"),
            ("mateIn1", "Mate in 1"),
            ("sacrifice", "Sacrifice"),
            ("deflection", "Deflection"),
            ("attraction", "Attraction"),
            ("intermezzo", "In-Between Move"),
            ("quietMove", "Quiet Move"),
            ("discoveredAttack", "Discovered Attack"),
            ("skewer", "Skewer"),
            ("pin", "Pin"),
            ("fork", "Fork"),
            ("trappedPiece", "Trapped Piece"),
            ("clearance", "Clearance"),
            ("interference", "Interference"),
            ("xRayAttack", "X-Ray Attack"),
            ("promotion", "Promotion"),
            ("exposedKing", "Exposed King"),
            ("kingsideAttack", "Kingside Attack"),
            ("rookEndgame", "Rook Endgame"),
            ("pawnEndgame", "Pawn Endgame"),
            ("queenEndgame", "Queen Endgame"),
            ("bishopEndgame", "Bishop Endgame"),
            ("knightEndgame", "Knight Endgame"),
            ("equality", "Saving Draw"),
            ("defensiveMove", "Defensive Save"),
            ("endgame", "Endgame Tactic"),
            ("crushing", "Winning Tactic"),
            ("advantage", "Tactical Edge"),
        ]
        let set = Set(themes)
        for (key, label) in priority where set.contains(key) {
            return label
        }
        if let kind = escapeKind {
            switch kind {
            case "counterStrike": return "Counter-Strike"
            case "endgameRescue": return "Endgame Rescue"
            default:              return "Defensive Save"
            }
        }
        return "Tactic"
    }
}

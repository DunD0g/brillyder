import Foundation

public enum EscapeTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case defensiveSave = "Defensive Save"
    case counterStrike = "Counter-Strike"
    case endgameRescue = "Endgame Rescue"
    case stalemateSwindle = "Stalemate & Perpetual"

    public var id: String { rawValue }

    public var badgeSymbol: String {
        switch self {
        case .defensiveSave:    return "shield.lefthalf.filled"
        case .counterStrike:    return "bolt.shield.fill"
        case .endgameRescue:    return "flag.checkered"
        case .stalemateSwindle: return "crown.fill"
        }
    }
}

public struct EscapePuzzle: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let theme: EscapeTheme
    public let fen: String
    /// Optional position before opponent's setup move (for Lichess CC0 real-game puzzles).
    public let setupFen: String?
    public let setupMoveUci: String?
    public let setupMoveSan: String?
    public let userColor: PieceColor
    /// Alternating sequence starting with user's move:
    /// `[userMove1, opponentReply1, userMove2, ...]`
    public let solutionUcis: [String]
    public let solutionSans: [String]
    public let rating: Int
    public let coachingTip: String
    public let isLichessCC0: Bool

    public var tier: PuzzleDifficultyTier {
        PuzzleDifficultyTier.tier(for: rating)
    }

    public var userMoveCount: Int {
        (solutionUcis.count + 1) / 2
    }

    public init(
        id: String,
        title: String,
        theme: EscapeTheme,
        fen: String,
        setupFen: String? = nil,
        setupMoveUci: String? = nil,
        setupMoveSan: String? = nil,
        userColor: PieceColor,
        solutionUcis: [String],
        solutionSans: [String],
        rating: Int = 1100,
        coachingTip: String,
        isLichessCC0: Bool = false
    ) {
        self.id = id
        self.title = title
        self.theme = theme
        self.fen = fen
        self.setupFen = setupFen
        self.setupMoveUci = setupMoveUci
        self.setupMoveSan = setupMoveSan
        self.userColor = userColor
        self.solutionUcis = solutionUcis
        self.solutionSans = solutionSans
        self.rating = rating
        self.coachingTip = coachingTip
        self.isLichessCC0 = isLichessCC0
    }
}

public enum EscapeLibrary {
    /// 6 classic verified stalemate sacrifices & perpetual shuttles (complementing the 48 real-game Lichess CC0 saves).
    public static let classicSwindles: [EscapePuzzle] = [
        EscapePuzzle(
            id: "escape-queen-g7-corner",
            title: "The Corner Queen Gift",
            theme: .stalemateSwindle,
            fen: "6k1/7p/7Q/8/8/8/5q2/7K w - - 0 1",
            userColor: .white,
            solutionUcis: ["h6g7", "g8g7"],
            solutionSans: ["Qg7+", "Kxg7"],
            rating: 950,
            coachingTip: "Your king on h1 already has zero legal moves because of Black's f2 queen. Give your queen away with check on g7 — Kxg7 is the only legal move and triggers instant stalemate!"
        ),
        EscapePuzzle(
            id: "escape-rook-f8-sac",
            title: "Back-Rank Rook Desperado",
            theme: .stalemateSwindle,
            fen: "6k1/6pp/5R2/8/8/6q1/3r4/7K w - - 0 1",
            userColor: .white,
            solutionUcis: ["f6f8", "g8f8"],
            solutionSans: ["Rf8+", "Kxf8"],
            rating: 1050,
            coachingTip: "Black's g3 queen freezes your h1 king and can't reach f8. Sacrifice your last piece with Rf8+! — Kxf8 is Black's only legal move and triggers instant stalemate."
        ),
        EscapePuzzle(
            id: "escape-rook-a7-gift",
            title: "The Unwanted Rook on a7",
            theme: .stalemateSwindle,
            fen: "kr6/pp6/R7/8/8/6q1/8/7K w - - 0 1",
            userColor: .white,
            solutionUcis: ["a6a7", "a8a7"],
            solutionSans: ["Rxa7+", "Kxa7"],
            rating: 1250,
            coachingTip: "Black's g3 queen locks your h1 king in the corner. Smash Rxa7+! — Black's b8 rook and b7 pawn trap their own king, so Kxa7 is forced stalemate."
        ),
        EscapePuzzle(
            id: "escape-rook-g7-swindle",
            title: "The Mad Rook on g7",
            theme: .stalemateSwindle,
            fen: "5nkr/5ppp/8/8/8/6R1/2q5/K7 w - - 0 1",
            userColor: .white,
            solutionUcis: ["g3g7", "g8g7"],
            solutionSans: ["Rxg7+", "Kxg7"],
            rating: 1380,
            coachingTip: "Your king on a1 is already stalemated by Qc2. Crash Rxg7+! — Black's own pieces box in their king, forcing Kxg7 stalemate."
        ),
        EscapePuzzle(
            id: "escape-perpetual-e1-h4",
            title: "Perpetual Escape Down a Queen",
            theme: .stalemateSwindle,
            fen: "6k1/1QR2ppp/8/8/8/4qP2/6P1/7K b - - 0 1",
            userColor: .black,
            solutionUcis: ["e3e1", "h1h2", "e1h4"],
            solutionSans: ["Qe1+", "Kh2", "Qh4+"],
            rating: 1520,
            coachingTip: "Down a queen and a rook! Start with Qe1+ (forcing Kh2), then swing Qh4+ (forcing Kg1) — White's king can never escape the e1-h4 perpetual shuttle."
        ),
        EscapePuzzle(
            id: "escape-perpetual-e8-h5",
            title: "The e8-h5 Perpetual Shuttle",
            theme: .stalemateSwindle,
            fen: "7k/6p1/4Qp2/8/8/8/1qr2PPP/6K1 w - - 0 1",
            userColor: .white,
            solutionUcis: ["e6e8", "h8h7", "e8h5"],
            solutionSans: ["Qe8+", "Kh7", "Qh5+"],
            rating: 1750,
            coachingTip: "Black is up a full queen and rook and threatens back-rank mate. Play Qe8+ (forcing Kh7), then Qh5+ (forcing Kg8) for an unstoppable perpetual draw!"
        ),
    ]

    /// Full 54-puzzle Escape Lab combining 48 multi-move Lichess CC0 real-game saves (800–2400 Elo)
    /// with 6 classic stalemate & perpetual swindles, sorted by difficulty rating.
    public static let allPuzzles: [EscapePuzzle] = {
        let lichessEscapes: [EscapePuzzle] = LichessPuzzlePack.escapePuzzles.map { p in
            let theme: EscapeTheme = {
                switch p.escapeKind {
                case "counterStrike": return .counterStrike
                case "endgameRescue": return .endgameRescue
                default:              return .defensiveSave
                }
            }()
            let movesNeeded = p.userMoveCount
            let oppAction = p.setupMoveSan.map { "Opponent just played \($0). " } ?? ""
            let titleText: String = {
                if p.primaryThemeLabel == theme.rawValue {
                    return "\(theme.rawValue) · \(movesNeeded)-Move Line"
                }
                return "\(theme.rawValue) · \(p.primaryThemeLabel)"
            }()
            let tipText: String = {
                switch theme {
                case .counterStrike:
                    return "\(oppAction)Don't just defend passively — find the exact \(movesNeeded)-move tactical counter (\(p.primaryThemeLabel.lowercased()))!"
                case .endgameRescue:
                    return "\(oppAction)Every tempo matters in this endgame. Find the precise \(movesNeeded)-move saving line!"
                default:
                    return "\(oppAction)You're under heavy fire — find the exact \(movesNeeded)-move defensive resource to survive and take over!"
                }
            }()
            return EscapePuzzle(
                id: p.id,
                title: titleText,
                theme: theme,
                fen: p.fen,
                setupFen: p.setupFen,
                setupMoveUci: p.setupMoveUci,
                setupMoveSan: p.setupMoveSan,
                userColor: p.userColor,
                solutionUcis: p.solutionUcis,
                solutionSans: p.solutionSans,
                rating: p.rating,
                coachingTip: tipText,
                isLichessCC0: true
            )
        }
        return (lichessEscapes + classicSwindles).sorted { lhs, rhs in
            if lhs.rating != rhs.rating { return lhs.rating < rhs.rating }
            return lhs.id < rhs.id
        }
    }()
}

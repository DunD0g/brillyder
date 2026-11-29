import Foundation

public enum StatsExportFormat: String, CaseIterable, Identifiable, Sendable {
    case structuredJSON = "Coach JSON"
    case llmCoachPrompt = "AI Prompt"
    case plainText = "Plain Text"

    public var id: String { rawValue }

    public var fileExtension: String {
        switch self {
        case .structuredJSON: return "json"
        case .llmCoachPrompt: return "md"
        case .plainText:      return "txt"
        }
    }

    public var subtitle: String {
        switch self {
        case .structuredJSON:
            return "Compact diagnostic Coach Snapshot JSON (trends, openings + common mistakes, impulse %, endgame conversion, critical FENs & FSRS leeches)."
        case .llmCoachPrompt:
            return "Ready-to-paste GM coaching prompt + full Markdown dossier for ChatGPT, Claude, or Gemini."
        case .plainText:
            return "Clean plain-text study report for Apple Notes, email, Discord, or personal logs."
        }
    }
}

public struct StatsExportOptions: Equatable, Sendable {
    public var format: StatsExportFormat
    public var minifyJSON: Bool
    public var includeMistakeExamples: Bool
    public var includeRecentGamesLog: Bool
    public var includeBrilliantHighlights: Bool
    public var includeRepertoireFsrs: Bool
    public var anonymizeNames: Bool

    public init(
        format: StatsExportFormat = .structuredJSON,
        minifyJSON: Bool = false,
        includeMistakeExamples: Bool = true,
        includeRecentGamesLog: Bool = true,
        includeBrilliantHighlights: Bool = true,
        includeRepertoireFsrs: Bool = true,
        anonymizeNames: Bool = false
    ) {
        self.format = format
        self.minifyJSON = minifyJSON
        self.includeMistakeExamples = includeMistakeExamples
        self.includeRecentGamesLog = includeRecentGamesLog
        self.includeBrilliantHighlights = includeBrilliantHighlights
        self.includeRepertoireFsrs = includeRepertoireFsrs
        self.anonymizeNames = anonymizeNames
    }
}

public struct StatsExportInput: Sendable {
    public let analyzedGames: [AnalyzedGame]
    public let snapshot: InsightsSnapshot
    public let advanced: AdvancedInsightsReport
    public let mistakeDeck: [MistakePuzzle]
    public let blownLeads: [BlownLeadPosition]
    public let vault: VaultCollection
    public let courses: [OpeningCourse]
    public let fsrsCards: [FsrsOpeningCard]
    public let handles: [String]
    public let primaryPlatform: GameSource
    public let dailyStreakDays: Int
    public let masteredEndgameCount: Int
    public let totalEndgameCount: Int
    public let solvedEscapeCount: Int
    public let totalEscapeCount: Int
    public let boardVisionBest: Int
    public let puzzleRushBlitzBest: Int
    public let puzzleRushSurvivalBest: Int

    public init(
        analyzedGames: [AnalyzedGame],
        snapshot: InsightsSnapshot,
        advanced: AdvancedInsightsReport,
        mistakeDeck: [MistakePuzzle],
        blownLeads: [BlownLeadPosition],
        vault: VaultCollection,
        courses: [OpeningCourse],
        fsrsCards: [FsrsOpeningCard],
        handles: [String],
        primaryPlatform: GameSource = .chesscom,
        dailyStreakDays: Int = 0,
        masteredEndgameCount: Int = 0,
        totalEndgameCount: Int = 0,
        solvedEscapeCount: Int = 0,
        totalEscapeCount: Int = 0,
        boardVisionBest: Int = 0,
        puzzleRushBlitzBest: Int = 0,
        puzzleRushSurvivalBest: Int = 0
    ) {
        self.analyzedGames = analyzedGames
        self.snapshot = snapshot
        self.advanced = advanced
        self.mistakeDeck = mistakeDeck
        self.blownLeads = blownLeads
        self.vault = vault
        self.courses = courses
        self.fsrsCards = fsrsCards
        self.handles = handles
        self.primaryPlatform = primaryPlatform
        self.dailyStreakDays = dailyStreakDays
        self.masteredEndgameCount = masteredEndgameCount
        self.totalEndgameCount = totalEndgameCount
        self.solvedEscapeCount = solvedEscapeCount
        self.totalEscapeCount = totalEscapeCount
        self.boardVisionBest = boardVisionBest
        self.puzzleRushBlitzBest = puzzleRushBlitzBest
        self.puzzleRushSurvivalBest = puzzleRushSurvivalBest
    }
}

// MARK: - Coach Snapshot Codable Schema (v1.1)

public struct CoachSnapshotPayload: Codable, Sendable {
    public struct RecordBlock: Codable, Sendable {
        public let w: Int
        public let d: Int
        public let l: Int
    }

    public struct PlayerBlock: Codable, Sendable {
        public let username: String
        public let handles: [String]
        public let platform: String
        public let primary_tc: String
        public let rating: Int?
        public let ratings_by_speed: [String: Int]
        public let perf_rating: Int?
        public let total_analyzed_games: Int
        public let overall_accuracy: Double
        public let record: RecordBlock
    }

    public struct StreakWinPctBlock: Codable, Sendable {
        public let zeroL: Int
        public let oneL: Int
        public let twoL: Int
        public let threeLPlus: Int

        enum CodingKeys: String, CodingKey {
            case zeroL = "0L"
            case oneL = "1L"
            case twoL = "2L"
            case threeLPlus = "3L_plus"
        }
    }

    public struct TrendsLast30Block: Codable, Sendable {
        public let games: Int
        public let record: RecordBlock
        public let avg_accuracy: Double
        public let eval_at_m10: Double?
        public let impulse_per_game: Double
        public let blown_lead_pct: Double
        public let streak_win_pct: StreakWinPctBlock
    }

    public struct ColorSplitBlock: Codable, Sendable {
        public let color: String
        public let games: Int
        public let record: RecordBlock
        public let win_pct: Double
        public let avg_acc: Double
        public let blunders_per_game: Double
        public let opening_acc: Double
        public let middlegame_acc: Double
        public let endgame_acc: Double
    }

    public struct SpeedSplitBlock: Codable, Sendable {
        public let speed: String
        public let games: Int
        public let win_pct: Double
        public let avg_acc: Double
        public let latest_rating: Int?
    }

    public struct OpeningCommonMistake: Codable, Sendable {
        public let ply: Int
        public let fen: String
        public let played: String
        public let best: String
        public let eval_drop: Double
    }

    public struct OpeningEntry: Codable, Sendable {
        public let eco: String
        public let name: String
        public let color: String
        public let games: Int
        public let win_pct: Double
        public let avg_acc: Double
        public let eval_m10: Double?
        public let common_mistake: OpeningCommonMistake?
    }

    public struct SeverityMetric: Codable, Sendable {
        public let count: Int
        public let avg_win_drop: Double
        public let impulse_pct: Double
        public let time_trouble_pct: Double
    }

    public struct MotifMetric: Codable, Sendable {
        public let motif: String
        public let count: Int
        public let avg_win_drop: Double
        public let impulse_pct: Double
    }

    public struct EndgameMetric: Codable, Sendable {
        public let type: String
        public let acc: Double
        public let moves: Int
        public let errors: Int
        public let conversion_win_pct: Double?
    }

    public struct ErrorSummaryBlock: Codable, Sendable {
        public let phase_accuracy: [String: Double]
        public let move_classifications: [String: Int]
        public let by_severity: [String: SeverityMetric]
        public let missed_motifs: [MotifMetric]
        public let endgames: [EndgameMetric]
    }

    public struct CriticalMistakeEntry: Codable, Sendable {
        public let game_id: String
        public let tc: String
        public let opening: String
        public let phase: String
        public let ply: Int
        public let fen: String
        public let played: String
        public let best: String
        public let eval_before: Double
        public let eval_after: Double
        public let win_drop: Double
        public let motif: String
        public let time_spent_sec: Double?
        public let clock_left_sec: Int?
    }

    public struct BlownLeadEntry: Codable, Sendable {
        public let game_id: String
        public let opening: String
        public let move_number: Int
        public let peak_eval: String
        public let fen: String
    }

    public struct BrilliantEntry: Codable, Sendable {
        public let opening: String
        public let move_number: Int
        public let color: String
        public let san: String
        public let eval: String
        public let fen: String
    }

    public struct FsrsCourseSummary: Codable, Sendable {
        public let course: String
        public let side: String
        public let total_cards: Int
        public let reviewed_cards: Int
        public let due_now: Int
        public let avg_stability_days: Double
    }

    public struct FsrsLeechEntry: Codable, Sendable {
        public let source: String
        public let tag: String
        public let fen: String
        public let expected: String
        public let lapses: Int
        public let attempts: Int
        public let first_try_pct: Double
        public let stability_days: Double
    }

    public struct FsrsBlock: Codable, Sendable {
        public let total_cards: Int
        public let reviewed_cards: Int
        public let due_now: Int
        public let retention_pct: Double
        public let courses: [FsrsCourseSummary]
        public let leeches: [FsrsLeechEntry]
    }

    public struct TrainingLabsBlock: Codable, Sendable {
        public let daily_streak_days: Int
        public let mistake_deck_count: Int
        public let mastered_endgames: Int
        public let total_endgames: Int
        public let solved_escapes: Int
        public let total_escapes: Int
        public let board_vision_best: Int
        public let puzzle_rush_blitz_best: Int
        public let puzzle_rush_survival_best: Int
    }

    public struct RecentGameEntry: Codable, Sendable {
        public let date: String
        public let color: String
        public let speed: String
        public let tc: String
        public let result: String
        public let acc: Double
        public let perf_elo: Int
        public let rating: Int?
        public let opp_rating: Int?
        public let opening: String
        public let blunders: Int
        public let mistakes: Int
        public let brilliants: Int
        public let eval_m10: Double?
    }

    public let export_version: String
    public let exported_at: String
    public let player: PlayerBlock
    public let trends_last_30: TrendsLast30Block
    public let color_split: [ColorSplitBlock]
    public let speed_breakdown: [SpeedSplitBlock]
    public let openings: [OpeningEntry]
    public let error_summary: ErrorSummaryBlock
    public let critical_mistakes: [CriticalMistakeEntry]?
    public let blown_leads: [BlownLeadEntry]
    public let brilliant_highlights: [BrilliantEntry]?
    public let fsrs: FsrsBlock?
    public let training_labs: TrainingLabsBlock
    public let recent_games: [RecentGameEntry]?
}

/// Compiles a complete, LLM-ready Coach Snapshot (JSON, Markdown AI Prompt, or Plain Text)
/// directly from on-device BrillyDer telemetry with zero external API calls.
public enum StatsExportService {
    public static func suggestedFilename(for format: StatsExportFormat, date: Date = Date()) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.timeZone = TimeZone.current
        return "brillyder-coach-snapshot-\(df.string(from: date)).\(format.fileExtension)"
    }

    /// Rough LLM token estimate (~4 characters per token).
    public static func estimatedTokenCount(for text: String) -> Int {
        max(1, Int((Double(text.count) / 4.0).rounded()))
    }

    public static func buildPayload(
        input: StatsExportInput,
        options: StatsExportOptions = StatsExportOptions()
    ) -> CoachSnapshotPayload {
        let isoDate = ISO8601DateFormatter().string(from: Date())
        let userGames = input.analyzedGames
            .filter { !$0.game.isCustomFenGame && !$0.plies.isEmpty }
            .compactMap { ag -> (ag: AnalyzedGame, color: PieceColor)? in
                guard let color = ag.game.resolvedUserColor(handles: input.handles) ?? ag.game.userColor else { return nil }
                return (ag, color)
            }
            .sorted { $0.ag.game.createdAt > $1.ag.game.createdAt }

        // Primary time control & rating
        let tcCounts = Dictionary(grouping: userGames.map { $0.ag.game.timeControlLabel }.filter { !$0.isEmpty && $0 != "Bot Arena" }, by: { $0 })
            .mapValues(\.count)
        let primaryTc = tcCounts.max(by: { $0.value < $1.value })?.key ?? "rapid"
        let ratingsDict = Dictionary(uniqueKeysWithValues: input.snapshot.currentRatings.map { ($0.speed.lowercased(), $0.rating) })
        let primaryRating = input.snapshot.currentRatings.first?.rating
            ?? userGames.first.flatMap { $0.color == .white ? $0.ag.game.white.rating : $0.ag.game.black.rating }

        let displayHandles: [String] = options.anonymizeNames
            ? ["Player"]
            : (input.handles.isEmpty ? ["Local Player"] : input.handles)
        let primaryUsername = displayHandles.first ?? "Player"

        let playerBlock = CoachSnapshotPayload.PlayerBlock(
            username: primaryUsername,
            handles: displayHandles,
            platform: input.primaryPlatform.rawValue,
            primary_tc: primaryTc,
            rating: primaryRating,
            ratings_by_speed: ratingsDict,
            perf_rating: input.snapshot.avgPerformanceElo,
            total_analyzed_games: input.snapshot.analyzedCount,
            overall_accuracy: round1(input.snapshot.avgAccuracy),
            record: .init(w: input.snapshot.wins, d: input.snapshot.draws, l: input.snapshot.losses)
        )

        let trendsLast30 = buildTrendsLast30(userGames: userGames, handles: input.handles)
        let colorSplit = buildColorSplit(userGames: userGames, handles: input.handles)
        let speedBreakdown = buildSpeedSplit(userGames: userGames, handles: input.handles)
        let openings = buildOpeningEntries(userGames: userGames, handles: input.handles)
        let errorSummary = buildErrorSummary(userGames: userGames, snapshot: input.snapshot, handles: input.handles)
        let criticalMistakes = options.includeMistakeExamples
            ? buildCriticalMistakes(userGames: userGames)
            : nil
        let blownLeadEntries: [CoachSnapshotPayload.BlownLeadEntry] = input.blownLeads.prefix(8).map { lead in
            CoachSnapshotPayload.BlownLeadEntry(
                game_id: lead.gameId,
                opening: lead.openingName,
                move_number: lead.moveNumber,
                peak_eval: lead.peakEvalDisplay,
                fen: lead.fen
            )
        }
        let brilliantHighlights: [CoachSnapshotPayload.BrilliantEntry]? = options.includeBrilliantHighlights
            ? input.vault.brilliants.prefix(12).map { b in
                CoachSnapshotPayload.BrilliantEntry(
                    opening: b.openingName ?? "Analyzed Game",
                    move_number: b.moveNumber,
                    color: b.color == .white ? "white" : "black",
                    san: b.san,
                    eval: b.evalDisplay,
                    fen: b.fen
                )
            }
            : nil
        let fsrsBlock: CoachSnapshotPayload.FsrsBlock? = options.includeRepertoireFsrs
            ? buildFsrsBlock(courses: input.courses, cards: input.fsrsCards)
            : nil
        let labsBlock = CoachSnapshotPayload.TrainingLabsBlock(
            daily_streak_days: input.dailyStreakDays,
            mistake_deck_count: input.mistakeDeck.count,
            mastered_endgames: input.masteredEndgameCount,
            total_endgames: input.totalEndgameCount,
            solved_escapes: input.solvedEscapeCount,
            total_escapes: input.totalEscapeCount,
            board_vision_best: input.boardVisionBest,
            puzzle_rush_blitz_best: input.puzzleRushBlitzBest,
            puzzle_rush_survival_best: input.puzzleRushSurvivalBest
        )
        let recentGames: [CoachSnapshotPayload.RecentGameEntry]? = options.includeRecentGamesLog
            ? buildRecentGames(userGames: Array(userGames.prefix(25)), handles: input.handles)
            : nil

        return CoachSnapshotPayload(
            export_version: "1.1",
            exported_at: isoDate,
            player: playerBlock,
            trends_last_30: trendsLast30,
            color_split: colorSplit,
            speed_breakdown: speedBreakdown,
            openings: openings,
            error_summary: errorSummary,
            critical_mistakes: criticalMistakes,
            blown_leads: blownLeadEntries,
            brilliant_highlights: brilliantHighlights,
            fsrs: fsrsBlock,
            training_labs: labsBlock,
            recent_games: recentGames
        )
    }

    public static func generate(
        input: StatsExportInput,
        options: StatsExportOptions = StatsExportOptions()
    ) -> String {
        let payload = buildPayload(input: input, options: options)
        switch options.format {
        case .structuredJSON:
            return encodeJSON(payload, minify: options.minifyJSON)
        case .llmCoachPrompt:
            return renderMarkdown(payload: payload, includeCoachPrompt: true)
        case .plainText:
            return renderPlainText(payload: payload)
        }
    }

    public static func encodeJSON(_ payload: CoachSnapshotPayload, minify: Bool = false) -> String {
        let encoder = JSONEncoder()
        if minify {
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        } else {
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        }
        guard let data = try? encoder.encode(payload),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    // MARK: - Aggregation Engines

    private static func extractEcoFromPgn(_ pgn: String) -> String {
        guard let range = pgn.range(of: #"(?i)\[ECO\s+"([^"]+)"\]"#, options: .regularExpression) else {
            return ""
        }
        let match = pgn[range]
        if let firstQuote = match.firstIndex(of: "\""),
           let lastQuote = match.lastIndex(of: "\""),
           firstQuote < lastQuote {
            return String(match[match.index(after: firstQuote)..<lastQuote]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return ""
    }

    private static func round1(_ v: Double) -> Double { (v * 10.0).rounded() / 10.0 }
    private static func round2(_ v: Double) -> Double { (v * 100.0).rounded() / 100.0 }

    private static func evalInPawns(_ score: EngineScore, for color: PieceColor) -> Double {
        let sign = color == .white ? 1.0 : -1.0
        if let m = score.mateWhite, m != 0 {
            let moverMates = (color == .white && m > 0) || (color == .black && m < 0)
            return moverMates ? 10.0 : -10.0
        }
        return round2(max(-10.0, min(10.0, Double(score.cpWhite) * sign / 100.0)))
    }

    private static func isImpulsePly(_ p: AnalyzedPly) -> Bool {
        if p.clockTag == "impulse" { return true }
        if let spent = p.timeSpentSeconds, let rem = p.clockSeconds, spent < 5.0 && rem > 180.0 {
            return true
        }
        return false
    }

    private static func isTimeTroublePly(_ p: AnalyzedPly) -> Bool {
        if p.clockTag == "time-trouble" { return true }
        if let rem = p.clockSeconds, rem < 60.0 { return true }
        return false
    }

    private static func buildTrendsLast30(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        handles: [String]
    ) -> CoachSnapshotPayload.TrendsLast30Block {
        let last30 = Array(userGames.prefix(30))
        let chronological = last30.reversed()

        var w = 0, d = 0, l = 0
        var accSum = 0.0
        var eval10s: [Double] = []
        var impulseCount = 0
        var eligibleLeads = 0
        var blownLeads = 0
        var priorLosses = 0
        var tiltData: [Int: (games: Int, wins: Int)] = [0: (0, 0), 1: (0, 0), 2: (0, 0), 3: (0, 0)]

        for (ag, color) in chronological {
            let res = ag.game.userResult(handles: handles)
            if res == "W" || res == "D" || res == "L" {
                if res == "W" { w += 1 } else if res == "D" { d += 1 } else { l += 1 }
                let key = min(3, priorLosses)
                var b = tiltData[key] ?? (0, 0)
                b.games += 1
                if res == "W" { b.wins += 1 }
                tiltData[key] = b
                priorLosses = (res == "L") ? (priorLosses + 1) : 0
            }

            let summary = color == .white ? ag.whiteSummary : ag.blackSummary
            accSum += summary.accuracy
            if ag.plies.count >= 20 {
                eval10s.append(evalInPawns(ag.plies[19].evalAfter, for: color))
            }

            for p in ag.plies where p.color == color && (p.classification == .blunder || p.classification == .mistake) {
                if isImpulsePly(p) { impulseCount += 1 }
            }

            let sign = color == .white ? 1.0 : -1.0
            if ag.plies.contains(where: { Double($0.evalAfter.cpWhite) * sign >= 250.0 }) {
                eligibleLeads += 1
                if res == "L" || res == "D" { blownLeads += 1 }
            }
        }

        func pct(_ k: Int) -> Int {
            let row = tiltData[k] ?? (0, 0)
            return row.games > 0 ? Int((Double(row.wins) / Double(row.games) * 100.0).rounded()) : 0
        }

        return CoachSnapshotPayload.TrendsLast30Block(
            games: last30.count,
            record: .init(w: w, d: d, l: l),
            avg_accuracy: last30.isEmpty ? 0 : round1(accSum / Double(last30.count)),
            eval_at_m10: eval10s.isEmpty ? nil : round2(eval10s.reduce(0, +) / Double(eval10s.count)),
            impulse_per_game: last30.isEmpty ? 0 : round2(Double(impulseCount) / Double(last30.count)),
            blown_lead_pct: eligibleLeads > 0 ? round1(Double(blownLeads) / Double(eligibleLeads) * 100.0) : 0,
            streak_win_pct: .init(zeroL: pct(0), oneL: pct(1), twoL: pct(2), threeLPlus: pct(3))
        )
    }

    private static func buildColorSplit(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        handles: [String]
    ) -> [CoachSnapshotPayload.ColorSplitBlock] {
        [PieceColor.white, PieceColor.black].compactMap { target in
            let subset = userGames.filter { $0.color == target }
            guard !subset.isEmpty else { return nil }
            var w = 0, d = 0, l = 0, blunders = 0
            var accSum = 0.0, opAcc = 0.0, midAcc = 0.0, endAcc = 0.0
            var opN = 0, midN = 0, endN = 0
            for (ag, color) in subset {
                switch ag.game.userResult(handles: handles) {
                case "W": w += 1
                case "D": d += 1
                case "L": l += 1
                default: break
                }
                let sum = color == .white ? ag.whiteSummary : ag.blackSummary
                accSum += sum.accuracy
                blunders += sum.count(for: .blunder)
                for p in ag.plies where p.color == color {
                    switch p.phase {
                    case .opening:    opAcc += p.accuracy; opN += 1
                    case .middlegame: midAcc += p.accuracy; midN += 1
                    case .endgame:    endAcc += p.accuracy; endN += 1
                    }
                }
            }
            let scored = max(1, w + d + l)
            return CoachSnapshotPayload.ColorSplitBlock(
                color: target == .white ? "white" : "black",
                games: subset.count,
                record: .init(w: w, d: d, l: l),
                win_pct: round1(Double(w) / Double(scored) * 100.0),
                avg_acc: round1(accSum / Double(subset.count)),
                blunders_per_game: round2(Double(blunders) / Double(subset.count)),
                opening_acc: opN > 0 ? round1(opAcc / Double(opN)) : 0,
                middlegame_acc: midN > 0 ? round1(midAcc / Double(midN)) : 0,
                endgame_acc: endN > 0 ? round1(endAcc / Double(endN)) : 0
            )
        }
    }

    private static func buildSpeedSplit(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        handles: [String]
    ) -> [CoachSnapshotPayload.SpeedSplitBlock] {
        let grouped = Dictionary(grouping: userGames) { item in
            item.ag.game.speed.isEmpty ? "rapid" : item.ag.game.speed.lowercased()
        }
        return grouped.map { speed, items in
            var w = 0, d = 0, l = 0
            var accSum = 0.0
            var latestRating: Int? = nil
            for (ag, color) in items {
                switch ag.game.userResult(handles: handles) {
                case "W": w += 1
                case "D": d += 1
                case "L": l += 1
                default: break
                }
                accSum += (color == .white ? ag.whiteSummary : ag.blackSummary).accuracy
                if latestRating == nil {
                    latestRating = (color == .white ? ag.game.white.rating : ag.game.black.rating)
                }
            }
            let scored = max(1, w + d + l)
            return CoachSnapshotPayload.SpeedSplitBlock(
                speed: speed,
                games: items.count,
                win_pct: round1(Double(w) / Double(scored) * 100.0),
                avg_acc: round1(accSum / Double(items.count)),
                latest_rating: latestRating
            )
        }
        .sorted { $0.games > $1.games }
    }

    private static func buildOpeningEntries(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        handles: [String]
    ) -> [CoachSnapshotPayload.OpeningEntry] {
        struct Key: Hashable {
            let name: String
            let color: PieceColor
        }
        struct Acc {
            var eco: String = ""
            var games = 0
            var w = 0
            var d = 0
            var l = 0
            var accSum = 0.0
            var eval10Sum = 0.0
            var eval10N = 0
            var earlyMistakes: [CoachSnapshotPayload.OpeningCommonMistake] = []
        }

        var map: [Key: Acc] = [:]
        for (ag, color) in userGames {
            let rawName = ag.openingLineDetected ?? ag.game.openingName
            let name = rawName.isEmpty ? "Unknown Opening" : rawName
            let key = Key(name: name, color: color)
            var acc = map[key] ?? Acc()
            if acc.eco.isEmpty {
                if !ag.game.openingEco.isEmpty {
                    acc.eco = ag.game.openingEco
                } else {
                    let pgnEco = extractEcoFromPgn(ag.game.pgn)
                    if !pgnEco.isEmpty { acc.eco = pgnEco }
                }
            }
            acc.games += 1
            switch ag.game.userResult(handles: handles) {
            case "W": acc.w += 1
            case "D": acc.d += 1
            case "L": acc.l += 1
            default: break
            }
            acc.accSum += (color == .white ? ag.whiteSummary : ag.blackSummary).accuracy
            if ag.plies.count >= 20 {
                acc.eval10Sum += evalInPawns(ag.plies[19].evalAfter, for: color)
                acc.eval10N += 1
            }

            // Capture the first notable opening/early-middlegame slip (ply <= 22) inside this opening
            if let earlyErr = ag.plies.first(where: { p in
                p.color == color
                    && p.ply <= 22
                    && (p.classification == .blunder || p.classification == .mistake || p.classification == .inaccuracy)
                    && !p.bestMoveSan.isEmpty
                    && p.bestMoveSan != p.san
            }) {
                let beforePawns = evalInPawns(earlyErr.evalBefore, for: color)
                let afterPawns = evalInPawns(earlyErr.evalAfter, for: color)
                let drop = round2(afterPawns - beforePawns)
                acc.earlyMistakes.append(.init(
                    ply: earlyErr.ply,
                    fen: earlyErr.beforeFen,
                    played: earlyErr.san,
                    best: earlyErr.bestMoveSan,
                    eval_drop: drop
                ))
            }
            map[key] = acc
        }

        return map.map { key, acc in
            let scored = max(1, acc.w + acc.d + acc.l)
            // Pick most frequent (or worst eval_drop) early mistake for this opening
            let groupedMistakes = Dictionary(grouping: acc.earlyMistakes) { "\($0.ply)|\($0.played)|\($0.best)" }
            let topCommon = groupedMistakes.values
                .sorted { lhs, rhs in
                    if lhs.count != rhs.count { return lhs.count > rhs.count }
                    return (lhs.first?.eval_drop ?? 0) < (rhs.first?.eval_drop ?? 0)
                }
                .first?.first

            return CoachSnapshotPayload.OpeningEntry(
                eco: acc.eco,
                name: key.name,
                color: key.color == .white ? "white" : "black",
                games: acc.games,
                win_pct: round1(Double(acc.w) / Double(scored) * 100.0),
                avg_acc: round1(acc.accSum / Double(acc.games)),
                eval_m10: acc.eval10N > 0 ? round2(acc.eval10Sum / Double(acc.eval10N)) : nil,
                common_mistake: topCommon
            )
        }
        .sorted { $0.games > $1.games }
        .prefix(16)
        .map { $0 }
    }

    private static func buildErrorSummary(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        snapshot: InsightsSnapshot,
        handles: [String]
    ) -> CoachSnapshotPayload.ErrorSummaryBlock {
        var classCounts: [MoveClassification: Int] = [:]
        struct SevAcc { var count = 0; var lossSum = 0.0; var impulse = 0; var timeTrouble = 0 }
        var sevMap: [MoveClassification: SevAcc] = [:]
        var motifMap: [String: (count: Int, lossSum: Double, impulse: Int)] = [:]
        var egMap: [EndgameCategory: (moves: Int, errors: Int, accSum: Double, gameIds: Set<String>, wonGameIds: Set<String>)] = [:]

        for (ag, color) in userGames {
            let res = ag.game.userResult(handles: handles)
            let userWon = (res == "W")

            for p in ag.plies where p.color == color {
                classCounts[p.classification, default: 0] += 1
                let impulse = isImpulsePly(p)
                let tt = isTimeTroublePly(p)

                if p.classification == .blunder || p.classification == .mistake || p.classification == .inaccuracy {
                    var s = sevMap[p.classification] ?? SevAcc()
                    s.count += 1
                    s.lossSum += p.winLoss
                    if impulse { s.impulse += 1 }
                    if tt { s.timeTrouble += 1 }
                    sevMap[p.classification] = s
                }

                if p.classification == .blunder || p.classification == .mistake {
                    let tag = p.coaching.tacticalTag
                    var m = motifMap[tag] ?? (0, 0, 0)
                    m.count += 1
                    m.lossSum += p.winLoss
                    if impulse { m.impulse += 1 }
                    motifMap[tag] = m
                }

                if p.phase == .endgame {
                    let cat = EndgameLibrary.classifyCategory(fen: p.beforeFen)
                    var e = egMap[cat] ?? (0, 0, 0, [], [])
                    e.moves += 1
                    if p.classification == .blunder || p.classification == .mistake { e.errors += 1 }
                    e.accSum += p.accuracy
                    e.gameIds.insert(ag.id)
                    if userWon { e.wonGameIds.insert(ag.id) }
                    egMap[cat] = e
                }
            }
        }

        func metric(for cls: MoveClassification) -> CoachSnapshotPayload.SeverityMetric {
            let s = sevMap[cls] ?? SevAcc()
            guard s.count > 0 else {
                return .init(count: 0, avg_win_drop: 0, impulse_pct: 0, time_trouble_pct: 0)
            }
            return .init(
                count: s.count,
                avg_win_drop: -round1(s.lossSum / Double(s.count)),
                impulse_pct: round1(Double(s.impulse) / Double(s.count) * 100.0),
                time_trouble_pct: round1(Double(s.timeTrouble) / Double(s.count) * 100.0)
            )
        }

        let bySeverity: [String: CoachSnapshotPayload.SeverityMetric] = [
            "blunder": metric(for: .blunder),
            "mistake": metric(for: .mistake),
            "inaccuracy": metric(for: .inaccuracy),
        ]

        let motifs = motifMap.map { tag, d in
            CoachSnapshotPayload.MotifMetric(
                motif: tag,
                count: d.count,
                avg_win_drop: -round1(d.lossSum / Double(max(1, d.count))),
                impulse_pct: round1(Double(d.impulse) / Double(max(1, d.count)) * 100.0)
            )
        }
        .sorted { $0.count > $1.count }
        .prefix(8)
        .map { $0 }

        let endgames = egMap.map { cat, d in
            let conv: Double? = d.gameIds.isEmpty
                ? nil
                : round1(Double(d.wonGameIds.count) / Double(d.gameIds.count) * 100.0)
            return CoachSnapshotPayload.EndgameMetric(
                type: cat.rawValue,
                acc: round1(d.accSum / Double(max(1, d.moves))),
                moves: d.moves,
                errors: d.errors,
                conversion_win_pct: conv
            )
        }
        .sorted { $0.acc < $1.acc }

        return CoachSnapshotPayload.ErrorSummaryBlock(
            phase_accuracy: [
                "opening": round1(snapshot.openingAccuracy),
                "middlegame": round1(snapshot.middlegameAccuracy),
                "endgame": round1(snapshot.endgameAccuracy),
            ],
            move_classifications: Dictionary(uniqueKeysWithValues: MoveClassification.allCases.map { ($0.rawValue, classCounts[$0] ?? 0) }),
            by_severity: bySeverity,
            missed_motifs: motifs,
            endgames: endgames
        )
    }

    private static func buildCriticalMistakes(
        userGames: [(ag: AnalyzedGame, color: PieceColor)]
    ) -> [CoachSnapshotPayload.CriticalMistakeEntry] {
        var candidates: [CoachSnapshotPayload.CriticalMistakeEntry] = []
        // Focus on the most recent 60 analyzed games so the LLM coaches current habits
        for (ag, color) in userGames.prefix(60) {
            let opening = ag.openingLineDetected ?? ag.game.openingName
            let severePlies = ag.plies
                .filter { p in
                    p.color == color
                        && (p.classification == .blunder || p.classification == .mistake)
                        && !p.bestMoveSan.isEmpty
                        && p.bestMoveSan != p.san
                }
                .sorted { $0.winLoss > $1.winLoss }

            // Up to 2 worst mistakes per game for broad coverage across different games
            for p in severePlies.prefix(2) {
                candidates.append(.init(
                    game_id: ag.id,
                    tc: ag.game.timeControlLabel,
                    opening: opening,
                    phase: p.phase.rawValue,
                    ply: p.ply,
                    fen: p.beforeFen,
                    played: p.san,
                    best: p.bestMoveSan,
                    eval_before: evalInPawns(p.evalBefore, for: color),
                    eval_after: evalInPawns(p.evalAfter, for: color),
                    win_drop: -round1(p.winLoss),
                    motif: p.coaching.tacticalTag,
                    time_spent_sec: p.timeSpentSeconds.map { round1($0) },
                    clock_left_sec: p.clockSeconds.map { Int($0.rounded()) }
                ))
            }
        }
        return Array(candidates.sorted { $0.win_drop < $1.win_drop }.prefix(15))
    }

    private static func buildFsrsBlock(
        courses: [OpeningCourse],
        cards: [FsrsOpeningCard]
    ) -> CoachSnapshotPayload.FsrsBlock {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        let courseById = Dictionary(courses.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        let reviewed = cards.filter { $0.fsrsState.reps > 0 || $0.attempts > 0 }
        let dueNow = cards.filter { $0.unlocked && $0.dueAt <= nowMs }.count

        let totalAttempts = cards.map(\.attempts).reduce(0, +)
        let totalFirstTry = cards.map(\.firstTryHits).reduce(0, +)
        let retentionPct: Double = totalAttempts > 0
            ? round1(Double(totalFirstTry) / Double(totalAttempts) * 100.0)
            : 0.0

        let courseRows: [CoachSnapshotPayload.FsrsCourseSummary] = courses.compactMap { course in
            let cCards = cards.filter { $0.courseId == course.id }
            let cReviewed = cCards.filter { $0.fsrsState.reps > 0 || $0.attempts > 0 }
            guard !cReviewed.isEmpty else { return nil }
            let cDue = cCards.filter { $0.unlocked && $0.dueAt <= nowMs }.count
            let avgStab = cReviewed.map { $0.fsrsState.stability }.reduce(0, +) / Double(cReviewed.count)
            return .init(
                course: course.name,
                side: course.side.rawValue,
                total_cards: cCards.count,
                reviewed_cards: cReviewed.count,
                due_now: cDue,
                avg_stability_days: round1(avgStab)
            )
        }
        .sorted { $0.reviewed_cards > $1.reviewed_cards }

        let leeches: [CoachSnapshotPayload.FsrsLeechEntry] = reviewed
            .filter { $0.fsrsState.lapses > 0 || ($0.attempts >= 2 && Double($0.firstTryHits) / Double(max(1, $0.attempts)) < 0.7) }
            .sorted { a, b in
                if a.fsrsState.lapses != b.fsrsState.lapses { return a.fsrsState.lapses > b.fsrsState.lapses }
                return a.fsrsState.stability < b.fsrsState.stability
            }
            .prefix(10)
            .map { card in
                let course = courseById[card.courseId]
                let line = course?.lines.first(where: { $0.id == card.lineId })
                let tag = [course?.name, line?.title].compactMap { $0 }.joined(separator: " · ")
                let firstPct = card.attempts > 0 ? round1(Double(card.firstTryHits) / Double(card.attempts) * 100.0) : 0
                return .init(
                    source: card.source == "game-deviation" ? "deviation" : "opening",
                    tag: tag.isEmpty ? card.courseId : tag,
                    fen: card.fen,
                    expected: card.expectedSan,
                    lapses: card.fsrsState.lapses,
                    attempts: card.attempts,
                    first_try_pct: firstPct,
                    stability_days: round1(card.fsrsState.stability)
                )
            }

        return CoachSnapshotPayload.FsrsBlock(
            total_cards: cards.count,
            reviewed_cards: reviewed.count,
            due_now: dueNow,
            retention_pct: retentionPct,
            courses: courseRows,
            leeches: leeches
        )
    }

    private static func buildRecentGames(
        userGames: [(ag: AnalyzedGame, color: PieceColor)],
        handles: [String]
    ) -> [CoachSnapshotPayload.RecentGameEntry] {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.timeZone = TimeZone(secondsFromGMT: 0)

        return userGames.map { ag, color in
            let sum = color == .white ? ag.whiteSummary : ag.blackSummary
            let eval10: Double? = ag.plies.count >= 20 ? evalInPawns(ag.plies[19].evalAfter, for: color) : nil
            return .init(
                date: df.string(from: Date(timeIntervalSince1970: Double(ag.game.createdAt) / 1000.0)),
                color: color == .white ? "W" : "B",
                speed: ag.game.speed.isEmpty ? "rapid" : ag.game.speed,
                tc: ag.game.timeControlLabel,
                result: ag.game.userResult(handles: handles),
                acc: round1(sum.accuracy),
                perf_elo: sum.estimatedElo,
                rating: color == .white ? ag.game.white.rating : ag.game.black.rating,
                opp_rating: color == .white ? ag.game.black.rating : ag.game.white.rating,
                opening: ag.openingLineDetected ?? ag.game.openingName,
                blunders: sum.count(for: .blunder),
                mistakes: sum.count(for: .mistake),
                brilliants: sum.count(for: .brilliant),
                eval_m10: eval10
            )
        }
    }

    private static func signedEval(_ val: Double?) -> String {
        guard let val else { return "n/a" }
        return val >= 0 ? String(format: "+%.2f", val) : String(format: "%.2f", val)
    }

    // MARK: - Markdown AI Coach Prompt Renderer

    private static func renderMarkdown(payload: CoachSnapshotPayload, includeCoachPrompt: Bool) -> String {
        var out: [String] = []
        let p = payload.player
        let t30 = payload.trends_last_30

        if includeCoachPrompt {
            out.append("""
            Act as a FIDE Grandmaster and practical chess improvement coach. Analyze my BrillyDer Coach Snapshot below and give me:
            1. My top 3 highest-impact Elo leaks (backed by my exact numbers, impulse %, and Last-30 trends) with concrete fixes.
            2. Opening repertoire diagnosis for White & Black — specifically addressing openings with negative Move-10 eval or recurring common mistakes.
            3. Tactical & endgame training priorities using my missed motifs, endgame conversion rates, and exact critical-mistake FENs (highlighting rushed vs miscalculated blunders).
            4. Time management & tilt-guard rules tailored to my impulse rates and consecutive-loss win rates.
            5. A focused 4-week daily study plan (15–20 min/day) including my FSRS opening leeches to turn Performance Elo into actual rating.

            ---
            """)
        }

        out.append("# BrillyDer Coach Snapshot (v\(payload.export_version))")
        out.append("- **Exported:** \(payload.exported_at)")
        out.append("- **Player:** \(p.username) (\(p.platform) · primary TC `\(p.primary_tc)`)")
        out.append("- **All-Time Analyzed:** \(p.total_analyzed_games) games (W \(p.record.w) / D \(p.record.d) / L \(p.record.l)) · **Accuracy:** \(String(format: "%.1f", p.overall_accuracy))%")
        if !p.ratings_by_speed.isEmpty {
            let line = p.ratings_by_speed.sorted(by: { $0.key < $1.key }).map { "\($0.key.capitalized): \($0.value)" }.joined(separator: " | ")
            out.append("- **Ratings:** \(line)" + (p.perf_rating.map { " · **Est. Performance Elo:** ~\($0)" } ?? ""))
        } else if let perf = p.perf_rating {
            out.append("- **Est. Performance Elo:** ~\(perf)")
        }

        out.append("\n## Recent Form (Last \(t30.games) Games)")
        out.append("- **Record:** \(t30.record.w)W-\(t30.record.d)D-\(t30.record.l)L · **Avg Acc:** \(String(format: "%.1f", t30.avg_accuracy))% · **Eval @ M10:** \(signedEval(t30.eval_at_m10))")
        out.append("- **Impulse Blunders/Game:** \(String(format: "%.2f", t30.impulse_per_game)) · **Blown Winning Leads (+2.5+):** \(String(format: "%.1f", t30.blown_lead_pct))%")
        out.append("- **Tilt Win % by Prior Losses:** 0L \(t30.streak_win_pct.zeroL)% | 1L \(t30.streak_win_pct.oneL)% | 2L \(t30.streak_win_pct.twoL)% | 3L+ \(t30.streak_win_pct.threeLPlus)%")

        if !payload.color_split.isEmpty {
            out.append("\n## White vs Black Breakdown")
            out.append("| Side | Games | W-D-L | Win % | Acc | Blunders/g | Opening | Middlegame | Endgame |")
            out.append("|---|---:|---|---:|---:|---:|---:|---:|---:|")
            for c in payload.color_split {
                out.append("| \(c.color.capitalized) | \(c.games) | \(c.record.w)-\(c.record.d)-\(c.record.l) | \(String(format: "%.1f", c.win_pct))% | \(String(format: "%.1f", c.avg_acc))% | \(String(format: "%.2f", c.blunders_per_game)) | \(String(format: "%.1f", c.opening_acc))% | \(String(format: "%.1f", c.middlegame_acc))% | \(String(format: "%.1f", c.endgame_acc))% |")
            }
        }

        out.append("\n## Error & Severity Summary")
        for key in ["blunder", "mistake", "inaccuracy"] {
            if let m = payload.error_summary.by_severity[key], m.count > 0 {
                out.append("- **\(key.capitalized):** \(m.count) total · avg \(String(format: "%.1f", m.avg_win_drop))% win drop · **\(String(format: "%.0f", m.impulse_pct))% impulse (<5s)** · \(String(format: "%.0f", m.time_trouble_pct))% time trouble (<60s)")
            }
        }

        if !payload.error_summary.missed_motifs.isEmpty {
            out.append("\n## Top Missed Tactical Motifs")
            for m in payload.error_summary.missed_motifs {
                out.append("- **\(m.motif):** \(m.count) errors · avg \(String(format: "%.1f", m.avg_win_drop))% win drop · \(String(format: "%.0f", m.impulse_pct))% impulse")
            }
        }

        if !payload.error_summary.endgames.isEmpty {
            out.append("\n## Endgame Weaknesses & Conversion")
            for e in payload.error_summary.endgames {
                let conv = e.conversion_win_pct.map { " · \(String(format: "%.0f", $0))% win conversion" } ?? ""
                out.append("- **\(e.type):** \(String(format: "%.1f", e.acc))% acc (\(e.errors) errors / \(e.moves) moves)\(conv)")
            }
        }

        if !payload.openings.isEmpty {
            out.append("\n## Opening Performance & Common Early Mistakes")
            out.append("| Side | ECO | Opening | Games | Win % | Acc | M10 | Common Early Mistake |")
            out.append("|---|---|---|---:|---:|---:|---:|---|")
            for o in payload.openings {
                let cm = o.common_mistake.map { "Ply \($0.ply): `\($0.played)` vs `\($0.best)` (\(signedEval($0.eval_drop)))" } ?? "—"
                out.append("| \(o.color.capitalized) | \(o.eco.isEmpty ? "—" : o.eco) | \(o.name) | \(o.games) | \(String(format: "%.0f", o.win_pct))% | \(String(format: "%.1f", o.avg_acc))% | \(signedEval(o.eval_m10)) | \(cm) |")
            }
        }

        if let mistakes = payload.critical_mistakes, !mistakes.isEmpty {
            out.append("\n## Critical Mistakes (With Exact FENs & Clock Context)")
            for (i, m) in mistakes.enumerated() {
                let spent = m.time_spent_sec.map { "spent \($0)s" } ?? "time n/a"
                let left = m.clock_left_sec.map { "\($0)s left" } ?? ""
                let clk = left.isEmpty ? spent : "\(spent), \(left)"
                out.append("\(i + 1). **\(m.opening)** (`\(m.tc)`, \(m.phase), ply \(m.ply)) · Played `\(m.played)` vs `\(m.best)` (\(signedEval(m.eval_before)) → \(signedEval(m.eval_after)), \(String(format: "%.1f", m.win_drop))% win · \(m.motif) · \(clk))")
                out.append("   - FEN: `\(m.fen)`")
            }
        }

        if !payload.blown_leads.isEmpty {
            out.append("\n## Blown Winning Leads (+2.5 or Better)")
            for b in payload.blown_leads {
                out.append("- **\(b.opening)** (Move \(b.move_number), Peak \(b.peak_eval)) · FEN: `\(b.fen)`")
            }
        }

        if let brils = payload.brilliant_highlights, !brils.isEmpty {
            out.append("\n## Brilliant Move Highlights (`!!`)")
            for b in brils {
                out.append("- **\(b.opening)** · M\(b.move_number) (\(b.color)): **`\(b.san)!!`** (\(b.eval)) · FEN: `\(b.fen)`")
            }
        }

        if let fsrs = payload.fsrs {
            out.append("\n## FSRS Opening Repertoire & Leeches")
            out.append("- **Cards:** \(fsrs.total_cards) total · \(fsrs.reviewed_cards) studied · \(fsrs.due_now) due now · **1st-Try Retention:** \(String(format: "%.1f", fsrs.retention_pct))%")
            if !fsrs.leeches.isEmpty {
                out.append("- **Hardest Cards (Leeches):**")
                for l in fsrs.leeches {
                    out.append("  - **\(l.tag)** (\(l.source)): expected `\(l.expected)` · \(l.lapses) lapses, \(String(format: "%.0f", l.first_try_pct))% 1st-try, stability \(String(format: "%.1f", l.stability_days))d · FEN: `\(l.fen)`")
                }
            }
        }

        let labs = payload.training_labs
        out.append("\n## Training Habits & Labs")
        out.append("- Streak: \(labs.daily_streak_days)d · Mistake Deck: \(labs.mistake_deck_count) · Endgames: \(labs.mastered_endgames)/\(labs.total_endgames) · Escapes: \(labs.solved_escapes)/\(labs.total_escapes) · Vision Best: \(labs.board_vision_best) · Rush Blitz/Survival: \(labs.puzzle_rush_blitz_best)/\(labs.puzzle_rush_survival_best)")

        if let recent = payload.recent_games, !recent.isEmpty {
            out.append("\n## Recent \(recent.count) Analyzed Games")
            out.append("| Date | Side | TC | Res | Acc | Perf | Rating vs Opp | Opening | ??/?/!! | M10 |")
            out.append("|---|---|---|---|---:|---:|---|---|---|---:|")
            for g in recent {
                let rPair = "\(g.rating.map(String.init) ?? "-") vs \(g.opp_rating.map(String.init) ?? "-")"
                out.append("| \(g.date) | \(g.color) | \(g.tc) | \(g.result) | \(String(format: "%.1f", g.acc))% | \(g.perf_elo) | \(rPair) | \(g.opening) | \(g.blunders)/\(g.mistakes)/\(g.brilliants) | \(signedEval(g.eval_m10)) |")
            }
        }

        return out.joined(separator: "\n")
    }

    // MARK: - Plain Text Renderer

    private static func renderPlainText(payload: CoachSnapshotPayload) -> String {
        var out: [String] = []
        let p = payload.player
        let t30 = payload.trends_last_30

        out.append("BRILLYDER COACH SNAPSHOT REPORT (v\(payload.export_version))")
        out.append("==========================================")
        out.append("Exported: \(payload.exported_at)")
        out.append("Player: \(p.username) (\(p.platform), primary TC \(p.primary_tc))")
        out.append("Analyzed Games: \(p.total_analyzed_games) (W \(p.record.w) / D \(p.record.d) / L \(p.record.l)) | Overall Acc: \(String(format: "%.1f", p.overall_accuracy))%")
        if !p.ratings_by_speed.isEmpty {
            let line = p.ratings_by_speed.sorted(by: { $0.key < $1.key }).map { "\($0.key.capitalized) \($0.value)" }.joined(separator: ", ")
            out.append("Ratings: \(line)" + (p.perf_rating.map { " | Est. Perf Elo: ~\($0)" } ?? ""))
        }

        out.append("\nLAST \(t30.games) GAMES TREND")
        out.append("  Record: \(t30.record.w)W-\(t30.record.d)D-\(t30.record.l)L | Avg Acc: \(String(format: "%.1f", t30.avg_accuracy))% | Eval @ M10: \(signedEval(t30.eval_at_m10))")
        out.append("  Impulse/game: \(String(format: "%.2f", t30.impulse_per_game)) | Blown Leads: \(String(format: "%.1f", t30.blown_lead_pct))%")
        out.append("  Tilt Win %: 0L \(t30.streak_win_pct.zeroL)% | 1L \(t30.streak_win_pct.oneL)% | 2L \(t30.streak_win_pct.twoL)% | 3L+ \(t30.streak_win_pct.threeLPlus)%")

        if !payload.color_split.isEmpty {
            out.append("\nWHITE VS BLACK")
            for c in payload.color_split {
                out.append("  \(c.color.capitalized): \(c.games)g (\(c.record.w)W-\(c.record.d)D-\(c.record.l)L, \(String(format: "%.1f", c.win_pct))%) | Acc \(String(format: "%.1f", c.avg_acc))% | \(String(format: "%.2f", c.blunders_per_game)) blunders/g | Op \(String(format: "%.1f", c.opening_acc))% / Mid \(String(format: "%.1f", c.middlegame_acc))% / End \(String(format: "%.1f", c.endgame_acc))%")
            }
        }

        out.append("\nERROR SEVERITY & IMPULSE RATES")
        for key in ["blunder", "mistake", "inaccuracy"] {
            if let m = payload.error_summary.by_severity[key], m.count > 0 {
                out.append("  \(key.capitalized): \(m.count) | avg \(String(format: "%.1f", m.avg_win_drop))% drop | \(String(format: "%.0f", m.impulse_pct))% impulse | \(String(format: "%.0f", m.time_trouble_pct))% time trouble")
            }
        }

        if !payload.error_summary.missed_motifs.isEmpty {
            out.append("\nTOP MISSED MOTIFS")
            for m in payload.error_summary.missed_motifs {
                out.append("  - \(m.motif): \(m.count) errors (avg \(String(format: "%.1f", m.avg_win_drop))% drop, \(String(format: "%.0f", m.impulse_pct))% impulse)")
            }
        }

        if !payload.error_summary.endgames.isEmpty {
            out.append("\nENDGAMES")
            for e in payload.error_summary.endgames {
                let conv = e.conversion_win_pct.map { " | \(String(format: "%.0f", $0))% win conv" } ?? ""
                out.append("  - \(e.type): \(String(format: "%.1f", e.acc))% (\(e.errors) err / \(e.moves) moves)\(conv)")
            }
        }

        if !payload.openings.isEmpty {
            out.append("\nOPENINGS")
            for o in payload.openings {
                let cm = o.common_mistake.map { " | Mistake ply \($0.ply): \($0.played) vs \($0.best) (\(signedEval($0.eval_drop)))" } ?? ""
                out.append("  - [\(o.color.prefix(1).uppercased())] \(o.eco.isEmpty ? "" : "\(o.eco) ")\(o.name): \(o.games)g, \(String(format: "%.0f", o.win_pct))% win, \(String(format: "%.1f", o.avg_acc))% acc, M10 \(signedEval(o.eval_m10))\(cm)")
            }
        }

        if let mistakes = payload.critical_mistakes, !mistakes.isEmpty {
            out.append("\nCRITICAL MISTAKES")
            for (i, m) in mistakes.enumerated() {
                let spent = m.time_spent_sec.map { "\($0)s spent" } ?? ""
                let left = m.clock_left_sec.map { "\($0)s left" } ?? ""
                let clk = [spent, left].filter { !$0.isEmpty }.joined(separator: ", ")
                out.append("  \(i + 1). \(m.opening) (\(m.phase), ply \(m.ply)) | \(m.played) vs \(m.best) (\(signedEval(m.eval_before)) -> \(signedEval(m.eval_after)), \(m.motif)\(clk.isEmpty ? "" : ", \(clk)"))")
                out.append("     FEN: \(m.fen)")
            }
        }

        if let fsrs = payload.fsrs {
            out.append("\nFSRS REPERTOIRE")
            out.append("  Total: \(fsrs.total_cards) | Studied: \(fsrs.reviewed_cards) | Due: \(fsrs.due_now) | Retention: \(String(format: "%.1f", fsrs.retention_pct))%")
            for l in fsrs.leeches {
                out.append("  - Leech: \(l.tag) | expected \(l.expected) | \(l.lapses) lapses, stability \(String(format: "%.1f", l.stability_days))d | FEN: \(l.fen)")
            }
        }

        return out.joined(separator: "\n")
    }
}

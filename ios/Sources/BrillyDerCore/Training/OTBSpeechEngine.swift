import Foundation

// MARK: - Natural Chess SAN-to-Speech Formatter

/// Converts Standard Algebraic Notation (SAN) and engine evaluations into clear, natural spoken English
/// for `AVSpeechSynthesizer` in Over-the-Board (OTB) Eyes-Free Mode.
public enum MoveSpeechFormatter {

    /// Converts a SAN move string (e.g. `"e4"`, `"exd5"`, `"Nbd7"`, `"O-O"`, `"e8=Q+"`)
    /// into natural spoken English (e.g. `"e 4"`, `"e takes d 5"`, `"Knight b to d 7"`,
    /// `"Castles kingside"`, `"e 8 promotes to Queen, check"`).
    public static func speakableMove(san rawSan: String) -> String {
        var s = rawSan.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }

        // Strip trailing annotations like !, ?, !!, !?
        while let last = s.last, last == "!" || last == "?" {
            s.removeLast()
        }

        // Extract trailing check (+) or checkmate (#)
        var suffix = ""
        if s.hasSuffix("#") {
            suffix = ", checkmate"
            s.removeLast()
        } else if s.hasSuffix("+") {
            suffix = ", check"
            s.removeLast()
        }

        // Castling
        let normalizedCastle = s.replacingOccurrences(of: "0", with: "O")
        if normalizedCastle == "O-O-O" {
            return "Castles queenside\(suffix)"
        }
        if normalizedCastle == "O-O" {
            return "Castles kingside\(suffix)"
        }

        // Promotion (=Q, =R, =B, =N)
        var promotionSpeech = ""
        if let eqIdx = s.firstIndex(of: "=") {
            let promoChar = s[s.index(after: eqIdx)...].first
            if let p = promoChar, let name = pieceWord(for: p) {
                promotionSpeech = " promotes to \(name)"
            }
            s = String(s[..<eqIdx])
        }

        // Optional leading piece letter (N, B, R, Q, K). Pawn moves omit "Pawn".
        var piecePrefix = ""
        if let first = s.first, let name = pieceWord(for: first), first.isUppercase {
            piecePrefix = name
            s.removeFirst()
        }

        // Capture indicator
        let isCapture = s.contains("x")
        let parts = s.split(separator: "x", maxSplits: 1, omittingEmptySubsequences: false)
        let preCapture: String
        let destPart: String
        if isCapture && parts.count == 2 {
            preCapture = String(parts[0])
            destPart = String(parts[1])
        } else {
            // Last 2 chars are the destination square (e.g. "d7" in "bd7" or "e4" in "e4")
            if s.count >= 2 {
                let splitIdx = s.index(s.endIndex, offsetBy: -2)
                preCapture = String(s[..<splitIdx])
                destPart = String(s[splitIdx...])
            } else {
                preCapture = ""
                destPart = s
            }
        }

        let spokenDest = speakableSquare(destPart)
        let spokenDisambig = speakableDisambiguation(preCapture)

        var tokens: [String] = []
        if !piecePrefix.isEmpty {
            tokens.append(piecePrefix)
        }

        if isCapture {
            if !spokenDisambig.isEmpty {
                tokens.append(spokenDisambig)
            }
            tokens.append("takes")
            tokens.append(spokenDest)
        } else {
            if !spokenDisambig.isEmpty {
                tokens.append(spokenDisambig)
                tokens.append("to")
            }
            tokens.append(spokenDest)
        }

        let core = tokens.filter { !$0.isEmpty }.joined(separator: " ")
        return "\(core)\(promotionSpeech)\(suffix)"
    }

    /// Formats an `EngineScore` into a concise spoken evaluation for voice command `"Eval"`.
    public static func speakableEvaluation(_ score: EngineScore) -> String {
        if score.isCheckmate == true {
            if score.cpWhite != 0 {
                return "Checkmate, \(score.cpWhite > 0 ? "White" : "Black") wins"
            }
            return "Checkmate"
        }
        if let mate = score.mateWhite {
            let moves = abs(mate)
            let side = mate > 0 ? "White" : "Black"
            if moves == 0 {
                return "Checkmate"
            }
            return "\(side) has mate in \(moves)"
        }
        let pawns = Double(score.cpWhite) / 100.0
        if abs(pawns) < 0.2 {
            return "Position is roughly equal, 0.0"
        }
        let formatted = String(format: "%.1f", abs(pawns))
        if pawns > 0 {
            return "White is ahead by plus \(formatted)"
        } else {
            return "Black is ahead by minus \(formatted)"
        }
    }

    private static func pieceWord(for ch: Character) -> String? {
        switch ch {
        case "N", "n": return "Knight"
        case "B", "b": return "Bishop"
        case "R", "r": return "Rook"
        case "Q", "q": return "Queen"
        case "K", "k": return "King"
        default:       return nil
        }
    }

    private static func speakableSquare(_ sq: String) -> String {
        guard sq.count == 2 else { return sq }
        let chars = Array(sq)
        return "\(chars[0]) \(chars[1])"
    }

    private static func speakableDisambiguation(_ raw: String) -> String {
        guard !raw.isEmpty else { return "" }
        return raw.map { String($0) }.joined(separator: " ")
    }
}

// MARK: - Spoken Move Parser & Homophone Normalizer

public enum OTBVoiceCommand: Equatable, Sendable {
    case repeatLastMove
    case undo
    case evaluation
    case hint
}

public enum SpokenChessParseResult: Equatable, Sendable {
    case move(ChessMove, san: String)
    case ambiguous(candidates: [String])
    case command(OTBVoiceCommand)
    case unrecognized(transcript: String)
}

/// Normalizes raw `SFSpeechRecognizer` transcripts (handling common English/iOS homophones
/// like `"night"`, `"see"`, `"bee"`, `"for"`, `"ate"`, `"before"`, `"castle short"`) and validates
/// candidate moves against `ChessBoard.legalMoves()`.
public enum SpokenMoveParser {

    /// Parses a raw speech transcript against the current `ChessBoard` position.
    public static func parse(transcript raw: String, on board: ChessBoard) -> SpokenChessParseResult {
        let cleaned = sanitize(raw)
        guard !cleaned.isEmpty else {
            return .unrecognized(transcript: raw)
        }

        // 1. Utility voice commands
        if let cmd = detectCommand(cleaned) {
            return .command(cmd)
        }

        // Precompute legal moves with their canonical SAN strings
        let legalWithSan: [(move: ChessMove, san: String)] = board.legalMoves().compactMap { m in
            var copy = board
            guard let applied = try? copy.apply(m) else { return nil }
            return (m, applied.san)
        }
        guard !legalWithSan.isEmpty else {
            return .unrecognized(transcript: raw)
        }

        // 2. Castling phrases
        if let castleSide = detectCastling(cleaned) {
            let target = castleSide == .kingside ? "O-O" : "O-O-O"
            let matches = legalWithSan.filter { stripCheckSymbols($0.san) == target }
            if let hit = matches.first, matches.count == 1 {
                return .move(hit.move, san: hit.san)
            }
            return .unrecognized(transcript: raw)
        }

        // 3. Tokenize & normalize homophones into structured chess tokens
        let tokens = tokenizeAndNormalize(cleaned)
        guard !tokens.isEmpty else {
            return .unrecognized(transcript: raw)
        }

        // 4. Direct UCI / coordinate-pair match (e.g. "e 2 to e 4" or "g 1 f 3")
        if let coordMatch = matchCoordinateMove(tokens: tokens, legalWithSan: legalWithSan) {
            return coordMatch
        }

        // 5. Algebraic speech match (piece + optional disambiguation + optional capture + dest square + optional promotion)
        return matchAlgebraicMove(tokens: tokens, legalWithSan: legalWithSan, rawTranscript: raw)
    }

    // MARK: - Internal Token Model

    private enum ChessToken: Equatable {
        case piece(PieceType)
        case file(Int)          // 0...7 (a...h)
        case rank(Int)          // 0...7 (1...8)
        case square(Square)
        case takes
        case promotes
        case pawnWord
    }

    private enum CastleKind {
        case kingside
        case queenside
    }

    private static func sanitize(_ raw: String) -> String {
        let lower = raw.lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "!", with: " ")
            .replacingOccurrences(of: "?", with: " ")
            .replacingOccurrences(of: "'", with: "")
        return lower
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .joined(separator: " ")
    }

    private static func detectCommand(_ cleaned: String) -> OTBVoiceCommand? {
        let repeatPhrases = ["repeat", "say again", "say that again", "last move", "what was the move", "what was that", "pardon"]
        if repeatPhrases.contains(where: { cleaned == $0 || cleaned.contains($0) }) {
            return .repeatLastMove
        }

        let undoPhrases = ["undo", "take back", "takeback", "go back"]
        if undoPhrases.contains(where: { cleaned == $0 || cleaned.contains($0) }) {
            return .undo
        }

        let evalPhrases = ["evaluation", "eval", "whats the score", "what is the score", "who is winning", "whos winning", "score"]
        if evalPhrases.contains(where: { cleaned == $0 || cleaned.contains($0) }) {
            return .evaluation
        }

        let hintPhrases = ["hint", "give me a hint", "suggest a move"]
        if hintPhrases.contains(where: { cleaned == $0 || cleaned.contains($0) }) {
            return .hint
        }

        return nil
    }

    private static func detectCastling(_ cleaned: String) -> CastleKind? {
        // Queenside first so "queenside" isn't shadowed
        let longPhrases = [
            "castle queenside", "castles queenside", "queenside castle",
            "castle long", "castles long", "long castle",
            "queen side castle", "castle queen side", "castles queen side",
            "o o o", "zero zero zero", "0 0 0", "triple o"
        ]
        if longPhrases.contains(where: { cleaned.contains($0) }) {
            return .queenside
        }

        let shortPhrases = [
            "castle kingside", "castles kingside", "kingside castle",
            "castle short", "castles short", "short castle",
            "king side castle", "castle king side", "castles king side",
            "o o", "zero zero", "0 0", "short castles"
        ]
        if shortPhrases.contains(where: { cleaned.contains($0) }) {
            return .kingside
        }
        // Bare "castle" / "castles" defaults to kingside only if no square follows
        if cleaned == "castle" || cleaned == "castles" {
            return .kingside
        }
        return nil
    }

    /// Splits fused tokens and normalizes iOS Speech Recognition homophones into typed `ChessToken`s.
    private static func tokenizeAndNormalize(_ cleaned: String) -> [ChessToken] {
        // Expand common fused speech recognition words first
        var rawWords: [String] = []
        for word in cleaned.split(separator: " ").map(String.init) {
            switch word {
            case "before", "bfore":
                rawWords.append("b")
                rawWords.append("4")
            case "afore":
                rawWords.append("a")
                rawWords.append("4")
            case "see4", "sea4":
                rawWords.append("c")
                rawWords.append("4")
            case "de4", "dee4":
                rawWords.append("d")
                rawWords.append("4")
            case "be4", "bee4":
                rawWords.append("b")
                rawWords.append("4")
            case "seafood":
                rawWords.append("c")
                rawWords.append("4")
            case "exd5", "exd4", "dxe5", "dxe4", "cxd5", "cxd4", "fxe5", "fxe4":
                // Direct SAN capture string like "exd5"
                let chars = Array(word)
                rawWords.append(String(chars[0]))
                rawWords.append("x")
                rawWords.append(String(chars[2...]))
            default:
                // Handle compact SAN tokens that Apple Speech occasionally emits directly,
                // such as "nf3", "bc4", "qd1", "e4", "d5", "nbd7", "rxe5", "bxf7"
                if let expanded = expandCompactSanToken(word) {
                    rawWords.append(contentsOf: expanded)
                } else {
                    rawWords.append(word)
                }
            }
        }

        // Convert words to typed tokens with context-aware handling of "to" (preposition vs rank 2)
        var tokens: [ChessToken] = []
        var i = 0
        while i < rawWords.count {
            let w = rawWords[i]
            let nextWord = (i + 1 < rawWords.count) ? rawWords[i + 1] : nil

            // Filler / noise words to ignore
            if w == "move" || w == "play" || w == "the" || w == "my" || w == "on" || w == "at" || w == "check" || w == "checkmate" || w == "mate" {
                i += 1
                continue
            }

            // Promotion keywords
            if w == "promotes" || w == "promote" || w == "promotion" || w == "equals" || w == "equal" || w == "becomes" || w == "into" {
                tokens.append(.promotes)
                i += 1
                continue
            }

            // Context-sensitive "to":
            // - If immediately after a .file token AND NOT followed by a file/square/piece, it means rank 2!
            //   (e.g. "e to" -> e2, "knight f to" -> Nf2, "d to d 4" -> d2 d4)
            // - Otherwise it's a connector preposition ("knight to f 3", "knight b to d 7", "promotes to queen").
            if w == "to" {
                if case .file(let f) = tokens.last {
                    let nextIsFileOrPieceOrRank: Bool = {
                        guard let nw = nextWord else { return false }
                        return parseRankWord(nw) != nil || parsePieceWord(nw) != nil
                    }()
                    // Look ahead: if next word is a file AND the word after that is a rank (e.g. "knight b to d 7"),
                    // then "to" is a preposition separating disambiguation "b" from destination "d7"!
                    let nextNextWord = (i + 2 < rawWords.count) ? rawWords[i + 2] : nil
                    let nextStartsSquare: Bool = {
                        guard let nw = nextWord else { return false }
                        if parseSquareWord(nw) != nil { return true }
                        if parseFileWord(nw) != nil, let nnw = nextNextWord, parseRankWord(nnw) != nil || nnw == "to" {
                            return true
                        }
                        return false
                    }()

                    if !nextIsFileOrPieceOrRank && !nextStartsSquare {
                        tokens.removeLast()
                        if let sq = Square(file: f, rank: 1) { // rank 2 is index 1
                            tokens.append(.square(sq))
                        }
                        i += 1
                        continue
                    }
                }
                i += 1
                continue
            }

            // Direct 2-char square like "e4", "d7"
            if let sq = parseSquareWord(w) {
                tokens.append(.square(sq))
                i += 1
                continue
            }

            // Piece words
            if let piece = parsePieceWord(w) {
                tokens.append(.piece(piece))
                i += 1
                continue
            }

            if w == "pawn" {
                tokens.append(.pawnWord)
                i += 1
                continue
            }

            // Capture words
            if w == "takes" || w == "take" || w == "captures" || w == "capture" || w == "by" || w == "x" || w == "times" {
                tokens.append(.takes)
                i += 1
                continue
            }

            // File words ("see", "bee", "dee", "ee", "ef", "gee", "aitch", "a".."h")
            if let f = parseFileWord(w) {
                // Fuse immediately with following rank if present (e.g. "e" + "4" -> e4)
                if let nw = nextWord, let r = parseRankWord(nw), let sq = Square(file: f, rank: r) {
                    tokens.append(.square(sq))
                    i += 2
                    continue
                }
                tokens.append(.file(f))
                i += 1
                continue
            }

            // Rank words ("one".."eight", "1".."8")
            if let r = parseRankWord(w) {
                if case .file(let f) = tokens.last, let sq = Square(file: f, rank: r) {
                    tokens.removeLast()
                    tokens.append(.square(sq))
                } else {
                    tokens.append(.rank(r))
                }
                i += 1
                continue
            }

            i += 1
        }

        return tokens
    }

    /// Expands compact algebraic strings like `"nf3"`, `"nbd7"`, `"bxf7"`, `"r1e2"`, `"e8q"`.
    private static func expandCompactSanToken(_ word: String) -> [String]? {
        let chars = Array(word)
        guard chars.count >= 2 && chars.count <= 6 else { return nil }

        // Already a pure 2-char square like "e4"
        if chars.count == 2 && isFileChar(chars[0]) && isRankChar(chars[1]) {
            return [word]
        }

        // Reject common English words that happen to start with piece letters (like "night", "rook", "queen", "king", "bishop", "before", "takes", "check")
        let englishWords: Set<String> = [
            "night", "nite", "knight", "knights", "rook", "rock", "bishop", "queen", "king",
            "pawn", "takes", "take", "check", "mate", "black", "white", "right", "back",
            "north", "eight", "three", "seven", "repeat", "score", "board", "hint",
            "castle", "short", "long", "file", "rank", "by", "be", "bee", "see", "sea",
            "dee", "ee", "ef", "eff", "gee", "age", "aitch", "for", "four", "five", "six",
            "one", "won", "two", "too", "to", "ate", "no", "not", "now", "new", "next"
        ]
        if englishWords.contains(word) { return nil }

        // Must contain at least one digit 1..8 to be a compact algebraic token
        guard chars.contains(where: { isRankChar($0) }) else { return nil }

        var result: [String] = []
        var idx = 0
        // Optional piece prefix (n, b, r, q, k) if not immediately followed by a digit (so "b4" stays square "b4", while "bf4" splits "bishop" + "f4")
        if idx < chars.count, "nbrqk".contains(chars[idx]) {
            let next = idx + 1 < chars.count ? chars[idx + 1] : nil
            if let next, !isRankChar(next) {
                switch chars[idx] {
                case "n": result.append("knight")
                case "b":
                    // Could be pawn capture "bxc4" vs bishop "bc4" / "bxf7"
                    // If next is 'x', leave ambiguous unless we check: actually "bxc4" vs "Bxc4" - handled below!
                    if next == "x" {
                        result.append("b")
                    } else {
                        result.append("bishop")
                    }
                case "r": result.append("rook")
                case "q": result.append("queen")
                case "k": result.append("king")
                default: break
                }
                idx += 1
            }
        }

        while idx < chars.count {
            let c = chars[idx]
            if c == "x" {
                result.append("x")
                idx += 1
            } else if c == "=" {
                result.append("promotes")
                idx += 1
            } else if isFileChar(c) && idx + 1 < chars.count && isRankChar(chars[idx + 1]) {
                result.append(String([c, chars[idx + 1]]))
                idx += 2
            } else if isFileChar(c) {
                result.append(String(c))
                idx += 1
            } else if isRankChar(c) {
                result.append(String(c))
                idx += 1
            } else {
                return nil
            }
        }
        return result.isEmpty ? nil : result
    }

    private static func matchCoordinateMove(
        tokens: [ChessToken],
        legalWithSan: [(move: ChessMove, san: String)]
    ) -> SpokenChessParseResult? {
        let squares = tokens.compactMap { tok -> Square? in
            if case .square(let sq) = tok { return sq }
            return nil
        }
        guard squares.count == 2 else { return nil }
        let fromSq = squares[0]
        let toSq = squares[1]

        // Optional trailing promotion piece
        let promoPiece = extractPromotionPiece(from: tokens)

        var matches = legalWithSan.filter { $0.move.from == fromSq && $0.move.to == toSq }
        if let promoPiece {
            matches = matches.filter { $0.move.promotion == promoPiece }
        } else if matches.count > 1 && matches.allSatisfy({ $0.move.promotion != nil }) {
            // Default unspecified pawn promotion to Queen
            if let queenHit = matches.first(where: { $0.move.promotion == .queen }) {
                return .move(queenHit.move, san: queenHit.san)
            }
        }

        if matches.count == 1, let hit = matches.first {
            return .move(hit.move, san: hit.san)
        }
        return nil
    }

    private static func matchAlgebraicMove(
        tokens: [ChessToken],
        legalWithSan: [(move: ChessMove, san: String)],
        rawTranscript: String
    ) -> SpokenChessParseResult {
        // Destination square is the LAST .square token in the utterance
        guard let destIndex = tokens.lastIndex(where: {
            if case .square = $0 { return true }
            return false
        }), case .square(let destSquare) = tokens[destIndex] else {
            return .unrecognized(transcript: rawTranscript)
        }

        let beforeDest = Array(tokens[..<destIndex])
        let afterDest = Array(tokens[(destIndex + 1)...])

        // Piece type (first .piece token before destination, if any)
        var pieceType: PieceType? = nil
        var explicitlyPawn = false
        var disambigFile: Int? = nil
        var disambigRank: Int? = nil
        var wantsCapture = false

        for tok in beforeDest {
            switch tok {
            case .piece(let pt):
                if pieceType == nil {
                    pieceType = pt
                }
            case .pawnWord:
                explicitlyPawn = true
            case .file(let f):
                disambigFile = f
            case .rank(let r):
                disambigRank = r
            case .square(let sq):
                disambigFile = sq.file
                disambigRank = sq.rank
            case .takes:
                wantsCapture = true
            case .promotes:
                break
            }
        }

        // Promotion piece after destination square (e.g. "e 8 promotes to queen" or "e 8 queen")
        let promoPiece: PieceType? = afterDest.compactMap { tok -> PieceType? in
            if case .piece(let pt) = tok, pt != .king && pt != .pawn {
                return pt
            }
            return nil
        }.first

        // Determine moving piece filter
        let targetPiece: PieceType = {
            if explicitlyPawn { return .pawn }
            if let pieceType { return pieceType }
            return .pawn
        }()

        // Helper to filter legal moves
        func filterLegal(piece: PieceType, requireCapture: Bool) -> [(move: ChessMove, san: String)] {
            legalWithSan.filter { entry in
                let m = entry.move
                guard m.to == destSquare else { return false }
                let cleanSan = stripCheckSymbols(entry.san)

                // Check piece type via SAN first char
                let movePiece = pieceTypeFromSan(cleanSan)
                guard movePiece == piece else { return false }

                if requireCapture && !cleanSan.contains("x") {
                    return false
                }
                if let f = disambigFile, m.from.file != f {
                    return false
                }
                if let r = disambigRank, m.from.rank != r {
                    return false
                }
                if let promo = promoPiece, m.promotion != promo {
                    return false
                }
                return true
            }
        }

        var matches = filterLegal(piece: targetPiece, requireCapture: wantsCapture)

        // Fallback for "b takes c4" where user meant Bishop ("b" homophone for Bishop? Unlikely, usually Pawn on b-file,
        // so we keep Pawn first; if 0 pawn matches and disambigFile == 1 ("b") and wantsCapture, try Bishop!)
        if matches.isEmpty && pieceType == nil && !explicitlyPawn && disambigFile == 1 && wantsCapture {
            matches = legalWithSan.filter { entry in
                entry.move.to == destSquare
                    && pieceTypeFromSan(stripCheckSymbols(entry.san)) == .bishop
                    && entry.san.contains("x")
            }
        }

        // If user said "takes" on a non-capture or omitted "takes" — if strict capture gave 0, do NOT accept a non-capture
        // (keeps illegal-move feedback honest).
        // Handle default queen promotion when promoPiece wasn't spoken
        if matches.count > 1 && promoPiece == nil && matches.allSatisfy({ $0.move.promotion != nil && $0.move.from == matches[0].move.from }) {
            if let queenHit = matches.first(where: { $0.move.promotion == .queen }) {
                return .move(queenHit.move, san: queenHit.san)
            }
        }

        if matches.count == 1, let hit = matches.first {
            return .move(hit.move, san: hit.san)
        }
        if matches.count > 1 {
            return .ambiguous(candidates: matches.map(\.san))
        }
        return .unrecognized(transcript: rawTranscript)
    }

    private static func extractPromotionPiece(from tokens: [ChessToken]) -> PieceType? {
        if let last = tokens.last, case .piece(let pt) = last, pt != .king && pt != .pawn {
            return pt
        }
        return nil
    }

    private static func pieceTypeFromSan(_ cleanSan: String) -> PieceType {
        guard let first = cleanSan.first else { return .pawn }
        switch first {
        case "N": return .knight
        case "B": return .bishop
        case "R": return .rook
        case "Q": return .queen
        case "K": return .king
        default:  return .pawn
        }
    }

    private static func stripCheckSymbols(_ san: String) -> String {
        san.replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: "#", with: "")
    }

    private static func parsePieceWord(_ w: String) -> PieceType? {
        switch w {
        case "knight", "knights", "night", "nights", "nite", "horse", "n":
            return .knight
        case "bishop", "bishops":
            return .bishop
        case "rook", "rooks", "rock", "rocks", "brook", "r":
            return .rook
        case "queen", "queens", "q":
            return .queen
        case "king", "kings", "k":
            return .king
        default:
            return nil
        }
    }

    private static func parseFileWord(_ w: String) -> Int? {
        switch w {
        case "a", "ay", "hey", "alpha":     return 0
        case "b", "bee", "be", "bravo":     return 1
        case "c", "see", "sea", "charlie":  return 2
        case "d", "dee", "delta":           return 3
        case "e", "ee", "echo":             return 4
        case "f", "ef", "eff", "foxtrot":   return 5
        case "g", "gee", "golf":            return 6
        case "h", "aitch", "age", "hotel":  return 7
        default:                            return nil
        }
    }

    private static func parseRankWord(_ w: String) -> Int? {
        switch w {
        case "1", "one", "won":       return 0
        case "2", "two", "too":       return 1
        case "3", "three", "free":    return 2
        case "4", "four", "for":      return 3
        case "5", "five":             return 4
        case "6", "six":              return 5
        case "7", "seven":            return 6
        case "8", "eight", "ate":     return 7
        default:                      return nil
        }
    }

    private static func parseSquareWord(_ w: String) -> Square? {
        let chars = Array(w)
        guard chars.count == 2, isFileChar(chars[0]), isRankChar(chars[1]) else { return nil }
        return Square(algebraic: w)
    }

    private static func isFileChar(_ c: Character) -> Bool {
        c >= "a" && c <= "h"
    }

    private static func isRankChar(_ c: Character) -> Bool {
        c >= "1" && c <= "8"
    }
}

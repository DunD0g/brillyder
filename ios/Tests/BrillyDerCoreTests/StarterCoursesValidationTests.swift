import Foundation
import Testing
@testable import BrillyDerCore

@Suite("Starter Courses 100% Legal SAN Validation")
struct StarterCoursesValidationTests {
    @Test("Every previewMoves, line moves, and wrongMoveTraps punishmentLine in starterCourses.json is 100% legal")
    func validateAllStarterCourses() throws {
        let courses = try CourseRepository.loadStarterCourses()
        #expect(courses.count >= 24)
        let ids = Set(courses.map(\.id))
        #expect(ids.contains("alien-gambit-core"))
        #expect(ids.contains("vienna-gambit-core"))
        #expect(ids.contains("stafford-gambit-core"))
        #expect(ids.contains("englund-gambit-core"))
        #expect(ids.contains("ruy-lopez-core"))
        #expect(ids.contains("scotch-game-core"))
        #expect(ids.contains("english-opening-core"))
        #expect(ids.contains("caro-kann-core"))
        #expect(ids.contains("queens-gambit-core"))
        #expect(ids.contains("queens-gambit-declined-core"))
        #expect(ids.contains("kings-indian-defense-core"))
        #expect(ids.contains("petrov-defense-core"))
        #expect(ids.contains("dutch-defense-core"))
        #expect(ids.contains("scandinavian-defense-core"))
        #expect(ids.contains("catalan-opening-core"))
        #expect(ids.contains("kings-gambit-core"))
        #expect(ids.contains("reti-opening-core"))
        let whiteCoursesCount = courses.filter { $0.side == .white }.count
        let blackCoursesCount = courses.filter { $0.side == .black }.count
        #expect(whiteCoursesCount == blackCoursesCount)
        if let stafford = courses.first(where: { $0.id == "stafford-gambit-core" }) {
            let lineIds = Set(stafford.lines.map(\.id))
            #expect(lineIds.contains("stafford-refused-4-nf3"))
            #expect(lineIds.contains("stafford-refused-3-nc3"))
            #expect(lineIds.contains("stafford-refused-3-bc4"))
        }
        if let qgBlack = courses.first(where: { $0.id == "queens-gambit-declined-core" }) {
            let lineIds = Set(qgBlack.lines.map(\.id))
            #expect(lineIds.contains("qgd-tartakower"))
            #expect(lineIds.contains("qga-mainline-c5"))
        }
        if let qgWhite = courses.first(where: { $0.id == "queens-gambit-core" }) {
            let lineIds = Set(qgWhite.lines.map(\.id))
            #expect(lineIds.contains("qga-c6-qf3-refutation"))
            #expect(lineIds.contains("qga-center-seizure"))
            #expect(lineIds.contains("qga-classical-e3-nf3"))
            #expect(lineIds.contains("qgd-exchange-minority"))
            #expect(lineIds.contains("qgd-classical-bg5"))
            #expect(lineIds.contains("qgd-slav-a4-stop"))
        }

        var totalPliesValidated = 0
        var totalTrapsValidated = 0
        var totalCounterLinesValidated = 0

        for course in courses {
            // 1. Validate mothershipSetup.previewMoves
            var previewBoard = ChessBoard()
            for san in course.mothershipSetup.previewMoves {
                _ = try previewBoard.apply(san: san)
                totalPliesValidated += 1
            }

            // 2. Validate every line & annotation traps
            for line in course.lines {
                var board = ChessBoard()
                var fensBeforePly: [String] = []
                for san in line.moves {
                    fensBeforePly.append(board.fen)
                    _ = try board.apply(san: san)
                    totalPliesValidated += 1
                }

                for ann in line.annotations {
                    guard let traps = ann.wrongMoveTraps else { continue }
                    guard ann.ply >= 0 && ann.ply < fensBeforePly.count else {
                        Issue.record("Annotation ply \(ann.ply) out of bounds in \(course.id)/\(line.id)")
                        continue
                    }
                    for trap in traps {
                        var trapBoard = try ChessBoard(fen: fensBeforePly[ann.ply])
                        _ = try trapBoard.apply(san: trap.playedSan)
                        for pSan in trap.punishmentLine {
                            _ = try trapBoard.apply(san: pSan)
                            totalPliesValidated += 1
                        }
                        totalTrapsValidated += 1
                    }
                }

                // 3. Hydrate FSRS cards cleanly
                let cards = try CourseRepository.hydrateLineCards(
                    courseId: course.id,
                    side: course.side,
                    line: line
                )
                #expect(!cards.isEmpty)
            }

            // 4. Validate every counterGuide line is 100% legal SAN
            let counters = course.counterGuide ?? []
            #expect(!counters.isEmpty, "Course \(course.id) should include counterGuide lines")
            for counter in counters {
                var cBoard = ChessBoard()
                #expect(!counter.moves.isEmpty, "Empty counter line in \(course.id)/\(counter.id)")
                for san in counter.moves {
                    _ = try cBoard.apply(san: san)
                    totalPliesValidated += 1
                }
                totalCounterLinesValidated += 1
            }
        }

        #expect(totalPliesValidated > 700)
        #expect(totalTrapsValidated > 0)
        #expect(totalCounterLinesValidated >= 32)
    }

    @Test("Fallback 60-Second Gravity Check flashes all have 100% legal expected moves")
    func validateFallbackGravityFlashes() throws {
        for flash in DailyCoachPlanner.fallbackGravityFlashes {
            var board = try ChessBoard(fen: flash.fen)
            let applied = try board.apply(uci: flash.expectedUci)
            #expect(applied.san == flash.expectedSan)
        }
    }

    @Test("All 54 Escape Lab puzzles (48 Lichess CC0 multi-move saves + 6 classic swindles) are 100% legal with valid Elo tiers")
    func validateNeverGiveUpEscapePuzzles() throws {
        let puzzles = EscapeLibrary.allPuzzles
        #expect(puzzles.count == 54)
        #expect(Set(puzzles.map(\.id)).count == puzzles.count)

        let beginnerCount = puzzles.filter { $0.tier == .beginner }.count
        let clubCount = puzzles.filter { $0.tier == .club }.count
        let masterCount = puzzles.filter { $0.tier == .master }.count
        #expect(beginnerCount >= 16)
        #expect(clubCount >= 16)
        #expect(masterCount >= 16)

        for puzzle in puzzles {
            if let setupFen = puzzle.setupFen, let setupUci = puzzle.setupMoveUci {
                var setupBoard = try ChessBoard(fen: setupFen)
                let appliedSetup = try setupBoard.apply(uci: setupUci)
                #expect(setupBoard.fen == puzzle.fen, "Setup FEN mismatch in \(puzzle.id)")
                if let expectedSan = puzzle.setupMoveSan {
                    #expect(appliedSetup.san == expectedSan)
                }
            }

            var board = try ChessBoard(fen: puzzle.fen)
            #expect(board.turn == puzzle.userColor)
            #expect(!board.isInCheck(board.turn.opposite))
            #expect(puzzle.solutionUcis.count == puzzle.solutionSans.count)
            #expect(!puzzle.solutionUcis.isEmpty)
            #expect(puzzle.rating >= 700 && puzzle.rating <= 2800)

            for (idx, uci) in puzzle.solutionUcis.enumerated() {
                let applied = try board.apply(uci: uci)
                #expect(applied.san == puzzle.solutionSans[idx], "SAN mismatch in \(puzzle.id) step \(idx)")

                // For classic 2-ply stalemate swindles, verify every legal opponent reply reaches stalemate
                if !puzzle.isLichessCC0 && idx == 0 {
                    let oppReplies = board.legalMoves()
                    #expect(!oppReplies.isEmpty, "Expected opponent replies in \(puzzle.id)")
                    if puzzle.solutionUcis.count == 2 {
                        for reply in oppReplies {
                            var testBoard = board
                            _ = try testBoard.apply(reply)
                            #expect(testBoard.outcome == .stalemate, "Opponent reply \(reply.uci) escapes stalemate in \(puzzle.id)!")
                        }
                    } else {
                        #expect(oppReplies.count == 1, "Expected 100% forced reply to perpetual check 1 in \(puzzle.id)")
                    }
                }
            }

            if !puzzle.isLichessCC0 {
                if puzzle.solutionUcis.count == 2 {
                    #expect(board.outcome == .stalemate, "Expected .stalemate outcome in \(puzzle.id)")
                } else {
                    #expect(board.isInCheck(board.turn), "Expected final perpetual move to deliver check in \(puzzle.id)")
                    let replies2 = board.legalMoves()
                    #expect(replies2.count == 1, "Expected 100% forced reply to check 2 in \(puzzle.id)")
                }
            } else {
                // Every Lichess CC0 Escape puzzle is a real multi-move line (>= 3 plies after setup = 2+ user moves)
                #expect(puzzle.solutionUcis.count >= 3, "Expected multi-move Lichess escape line in \(puzzle.id)")
            }
        }
    }

    @Test("All 250 Lichess CC0 Puzzle Rush tactics are 100% legal and respect ≤1200 Beginner vs Full Ramp tracks")
    func validateLichessCC0RushPuzzlePack() throws {
        let rush = LichessPuzzlePack.rushPuzzles
        #expect(rush.count == 250)
        #expect(Set(rush.map(\.id)).count == rush.count)

        for p in rush {
            if let setupFen = p.setupFen, let setupUci = p.setupMoveUci {
                var setupBoard = try ChessBoard(fen: setupFen)
                let appliedSetup = try setupBoard.apply(uci: setupUci)
                #expect(setupBoard.fen == p.fen)
                #expect(appliedSetup.san == p.setupMoveSan)
            }
            var board = try ChessBoard(fen: p.fen)
            #expect(board.turn == p.userColor)
            #expect(p.solutionUcis.count == p.solutionSans.count)
            #expect(!p.solutionUcis.isEmpty)
            for (idx, uci) in p.solutionUcis.enumerated() {
                let applied = try board.apply(uci: uci)
                #expect(applied.san == p.solutionSans[idx], "Rush SAN mismatch in \(p.id)")
            }
        }

        // Beginner track strictly caps at ≤1200 Elo
        let begDeck = LichessPuzzlePack.buildRushDeck(track: .beginner)
        #expect(begDeck.count == 70)
        #expect(begDeck.allSatisfy { $0.rating <= 1200 })

        // Full Ramp spans from <1000 warmup up to >2200 masters
        let fullDeck = LichessPuzzlePack.buildRushDeck(track: .fullRamp)
        #expect(fullDeck.count == 250)
        #expect((fullDeck.first?.rating ?? 9999) <= 1000)
        #expect((fullDeck.last?.rating ?? 0) >= 2200)
    }

    @Test("OpeningExplorerCoach analyzes book lines, counter weapons, traps, and coach opponent replies")
    func validateOpeningExplorerCoach() throws {
        let courses = try CourseRepository.loadStarterCourses()
        let course = try #require(courses.first { $0.lines.count >= 2 && ($0.counterGuide?.isEmpty == false) })
        let firstLine = try #require(course.lines.first)

        // 1. Analyze context at move 1 (after first ply of firstLine)
        var board = ChessBoard()
        let firstApplied = try board.apply(san: firstLine.moves[0])
        let ctx = OpeningExplorerCoach.analyzeContext(
            course: course,
            selectedLineId: firstLine.id,
            playedSans: [firstApplied.san],
            board: board
        )
        #expect(ctx.inRepertoire)
        #expect(!ctx.nextBookMoves.isEmpty)
        #expect(ctx.nextBookMoves.first?.isCurrentLine == true)

        // 2. Strict book reply returns the exact repertoire move
        let bookReply = OpeningExplorerCoach.chooseCoachOpponentReply(
            style: .strictBook,
            context: ctx,
            engineEval: nil,
            board: board,
            seed: 3
        )
        #expect(bookReply != nil)
        #expect(bookReply?.move.uci == ctx.nextBookMoves.first?.uci)

        // 3. Move grading classifies Book, Best, Inaccuracy, and Blunder accurately
        let preEval = EngineEval(
            fen: board.fen,
            depth: 18,
            bestMoveUci: "e7e5",
            pv: ["e7e5"],
            score: ChessMath.buildEngineScore(cpWhite: 30),
            lines: [MultiPvLine(multipv: 1, bestMoveUci: "e7e5", pv: ["e7e5"], score: ChessMath.buildEngineScore(cpWhite: 30))]
        )
        let blunderAfter = EngineEval(
            fen: board.fen,
            depth: 18,
            bestMoveUci: "d1h5",
            pv: ["d1h5"],
            score: ChessMath.buildEngineScore(cpWhite: 360),
            lines: [MultiPvLine(multipv: 1, bestMoveUci: "d1h5", pv: ["d1h5"], score: ChessMath.buildEngineScore(cpWhite: 360))]
        )
        let bookGrade = OpeningExplorerCoach.gradePlayedMove(
            playedSan: "e5",
            playedUci: "e7e5",
            moverColor: .black,
            beforeFen: board.fen,
            beforeEval: preEval,
            afterEval: nil,
            wasRepertoireMove: true,
            repertoirePlan: "Claim the center.",
            triggeredTrap: nil
        )
        #expect(bookGrade.kind == .book)
        #expect(!bookGrade.isMistakeOrWorse)

        let blunderGrade = OpeningExplorerCoach.gradePlayedMove(
            playedSan: "f6",
            playedUci: "f7f6",
            moverColor: .black,
            beforeFen: board.fen,
            beforeEval: preEval,
            afterEval: blunderAfter,
            wasRepertoireMove: false,
            repertoirePlan: nil,
            triggeredTrap: nil
        )
        #expect(blunderGrade.kind == .blunder)
        #expect(blunderGrade.isMistakeOrWorse)
        #expect(blunderGrade.cpLoss >= 300)
    }

    @Test("BotOpeningBookResolver guides full 16-ply Stafford 6.Bg5 Mate Trap all the way to checkmate")
    func validateStaffordFullLineBookGuidance() throws {
        let courses = try CourseRepository.loadStarterCourses()
        let stafford = try #require(courses.first { $0.name.localizedCaseInsensitiveContains("Stafford") })
        let trapLine = try #require(stafford.lines.first { $0.id == "stafford-bg5-mate-trap" })
        #expect(trapLine.moves.count == 16)

        var board = ChessBoard()
        var played: [String] = []
        let selection: BotOpeningSelection = .course(courseId: stafford.id, lineId: trapLine.id)

        for (ply, expectedSan) in trapLine.moves.enumerated() {
            if ply.isMultiple(of: 2) {
                // White (bot) turn — must ALWAYS follow the full trap line through ply 14 (8. Ke2), never stopping at ply 8!
                let nextBook = BotOpeningBookResolver.nextBookMove(
                    board: board,
                    sanHistory: played,
                    selection: .freePlay,
                    courses: courses,
                    opponentSelection: selection,
                    guideOpponentOpening: true
                )
                let match = try #require(nextBook, "Bot dropped out of Stafford trap line early at ply \(ply) (expected \(expectedSan))")
                #expect(OpeningExplorerCoach.cleanSAN(match.san) == OpeningExplorerCoach.cleanSAN(expectedSan))
                let applied = try board.apply(match.move)
                played.append(applied.san)
            } else {
                // Black (user) plays the trap move
                let applied = try board.apply(san: expectedSan)
                played.append(applied.san)
            }
        }
        if case .checkmate(let winner) = board.outcome {
            #expect(winner == .black)
        } else {
            Issue.record("Expected Black checkmate after 8...Bg4#, got \(board.outcome)")
        }
    }
}

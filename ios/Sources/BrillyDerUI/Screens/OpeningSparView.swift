import SwiftUI
import BrillyDerCore

// MARK: - Chessly-Style Variation Switcher Bar & Picker Sheet

/// Full-width non-clipped variation switcher bar used in Walk, Drill, and Spar modes.
struct OpeningVariationSwitcherBar: View {
    let course: OpeningCourse
    @Binding var selectedLineIndex: Int
    let includeAnyOption: Bool
    @Binding var sparAnyLine: Bool
    let surfaceStyle: SurfaceStyle
    let recallProvider: (OpeningLine) -> (recallPct: Int, reviewedCount: Int, dueCount: Int)
    let onChanged: () -> Void

    @State private var showingPicker: Bool = false

    private var safeIndex: Int {
        guard !course.lines.isEmpty else { return 0 }
        return max(0, min(selectedLineIndex, course.lines.count - 1))
    }

    private var activeLine: OpeningLine? {
        guard !course.lines.isEmpty else { return nil }
        return course.lines[safeIndex]
    }

    var body: some View {
        HStack(spacing: 8) {
            if !sparAnyLine && course.lines.count > 1 {
                Button {
                    selectedLineIndex = (safeIndex - 1 + course.lines.count) % course.lines.count
                    onChanged()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .frame(width: 30, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Previous Variation")
            }

            Button {
                showingPicker = true
            } label: {
                HStack(spacing: 8) {
                    if sparAnyLine && includeAnyOption {
                        Text("ANY")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(BrillyPalette.voidBg)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(BrillyPalette.warpPurpleText))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("All \(course.lines.count) Variations (Surprise Me)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.inkPrimary)
                                .lineLimit(1)
                            Text("Bot picks & follows matching lines from this course")
                                .font(.system(size: 10))
                                .foregroundStyle(BrillyPalette.inkSecondary)
                                .lineLimit(1)
                        }
                    } else if let line = activeLine {
                        let stats = recallProvider(line)
                        Text(line.eco)
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(BrillyPalette.voidBg)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(BrillyPalette.brillyTeal))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(line.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrillyPalette.inkPrimary)
                                .lineLimit(1)
                            Text("Line \(safeIndex + 1)/\(course.lines.count) · \(stats.reviewedCount > 0 ? "\(stats.recallPct)% recall" : "Tap to switch line")")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(BrillyPalette.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .brillySurface(surfaceStyle, cornerRadius: 14, tint: BrillyPalette.brillyTeal, interactive: true)
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            if !sparAnyLine && course.lines.count > 1 {
                Button {
                    selectedLineIndex = (safeIndex + 1) % course.lines.count
                    onChanged()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .frame(width: 30, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next Variation")
            }
        }
        .sheet(isPresented: $showingPicker) {
            OpeningVariationPickerSheet(
                course: course,
                selectedLineIndex: $selectedLineIndex,
                includeAnyOption: includeAnyOption,
                sparAnyLine: $sparAnyLine,
                surfaceStyle: surfaceStyle,
                recallProvider: recallProvider,
                onPicked: onChanged
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

/// Chessly-inspired Variations / Chapters Drawer Sheet with full titles, move previews & mastery bars.
struct OpeningVariationPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let course: OpeningCourse
    @Binding var selectedLineIndex: Int
    let includeAnyOption: Bool
    @Binding var sparAnyLine: Bool
    let surfaceStyle: SurfaceStyle
    let recallProvider: (OpeningLine) -> (recallPct: Int, reviewedCount: Int, dueCount: Int)
    let onPicked: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                CosmicVoidBackdrop(style: surfaceStyle)

                ScrollView {
                    VStack(spacing: 10) {
                        if includeAnyOption {
                            Button {
                                sparAnyLine = true
                                onPicked()
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "shuffle.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(BrillyPalette.warpPurpleText)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("All \(course.lines.count) Variations (Surprise Me)")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(BrillyPalette.inkPrimary)
                                        Text("Bot dynamically follows matching lines from the whole course.")
                                            .font(.caption2)
                                            .foregroundStyle(BrillyPalette.inkSecondary)
                                    }
                                    Spacer()
                                    if sparAnyLine {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(BrillyPalette.brillyTeal)
                                    }
                                }
                                .padding(13)
                                .brillySurface(surfaceStyle, cornerRadius: 16, tint: sparAnyLine ? BrillyPalette.warpPurple : nil, interactive: true)
                                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        ForEach(Array(course.lines.enumerated()), id: \.element.id) { idx, line in
                            let isSelected = !sparAnyLine && idx == selectedLineIndex
                            let stats = recallProvider(line)

                            Button {
                                sparAnyLine = false
                                selectedLineIndex = idx
                                onPicked()
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 7) {
                                    HStack(spacing: 8) {
                                        Text(line.eco)
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundStyle(BrillyPalette.voidBg)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(isSelected ? BrillyPalette.brillyTeal : BrillyPalette.goldAmber))

                                        Text("Line \(idx + 1)")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(BrillyPalette.inkSecondary)

                                        Spacer()

                                        if stats.dueCount > 0 {
                                            Text("\(stats.dueCount) due")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(BrillyPalette.brillyTeal)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(BrillyPalette.brillyTeal.opacity(0.16)))
                                        }

                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(BrillyPalette.brillyTeal)
                                        }
                                    }

                                    Text(line.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(BrillyPalette.inkPrimary)
                                        .multilineTextAlignment(.leading)

                                    Text(line.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(BrillyPalette.inkSecondary)
                                        .multilineTextAlignment(.leading)

                                    Text(formatOpeningMoves(line.moves))
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(BrillyPalette.brillyTeal.opacity(0.9))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)

                                    HStack(spacing: 8) {
                                        ProgressView(value: Double(stats.recallPct), total: 100.0)
                                            .tint(stats.reviewedCount > 0 ? BrillyPalette.brillyTeal : Color.white.opacity(0.2))
                                        Text(stats.reviewedCount > 0 ? "\(stats.recallPct)%" : "New")
                                            .font(.caption2.monospacedDigit().weight(.bold))
                                            .foregroundStyle(stats.reviewedCount > 0 ? BrillyPalette.brillyTeal : BrillyPalette.inkSecondary)
                                            .frame(minWidth: 34, alignment: .trailing)
                                    }
                                }
                                .padding(13)
                                .brillySurface(surfaceStyle, cornerRadius: 16, tint: isSelected ? BrillyPalette.brillyTeal : nil, interactive: true)
                                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .navigationTitle("Choose Variation")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Formats `["e4", "c6", "d4", "d5"]` into `"1. e4 c6  2. d4 d5"`.
func formatOpeningMoves(_ moves: [String], maxPlies: Int = 14) -> String {
    let slice = moves.prefix(maxPlies)
    var chunks: [String] = []
    var i = 0
    while i < slice.count {
        let num = (i / 2) + 1
        let w = slice[i]
        if i + 1 < slice.count {
            chunks.append("\(num). \(w) \(slice[i + 1])")
        } else {
            chunks.append("\(num). \(w)")
        }
        i += 2
    }
    if moves.count > maxPlies {
        chunks.append("…")
    }
    return chunks.joined(separator: "  ")
}

// MARK: - Chessly-Style Spar vs Bot View ("Play into the Opening vs Bot")

struct OpeningSparView: View {
    enum SparStartMode: String, CaseIterable, Identifiable {
        case fromMoveOne = "Play Into Line"
        case fromTabiya = "Start at Tabiya"
        var id: String { rawValue }
    }

    private struct SparMoveRecord: Identifiable {
        let id: Int // 1-based ply
        let san: String
        let uci: String
        let from: Square
        let to: Square
        let afterFen: String
        let wasBook: Bool
        let evalScore: EngineScore?
    }

    @Environment(BrillyAppStore.self) private var store

    let course: OpeningCourse
    @Binding var selectedLineIndex: Int
    let otbController: OTBVoiceController
    let isActiveTab: Bool
    let recallProvider: (OpeningLine) -> (recallPct: Int, reviewedCount: Int, dueCount: Int)
    let onOpenInAnalyze: () -> Void

    @State private var sparAnyLine: Bool = false
    @State private var startMode: SparStartMode = .fromMoveOne
    @State private var botProfile: BotProfile = .club1000
    @State private var showingBotPicker: Bool = false
    @State private var showEvalBar: Bool = false

    // Live game state
    @State private var board: ChessBoard = ChessBoard()
    @State private var moveHistory: [SparMoveRecord] = []
    @State private var positionCounts: [String: Int] = [:]
    @State private var liveScore: EngineScore = ChessMath.buildEngineScore(cpWhite: 0)
    @State private var isThinking: Bool = false
    @State private var resultString: String = "*"
    @State private var bookStatusText: String = "Play your opening moves — bot will guide the variation."
    @State private var bookStatusTint: Color = BrillyPalette.brillyTeal
    @State private var inBook: Bool = true
    @State private var hintArrow: BoardArrow? = nil

    @State private var localSwiftEngine = BrillyNativeEngine()
    @State private var botTask: Task<Void, Never>? = nil
    @State private var hintTask: Task<Void, Never>? = nil
    @State private var gameGeneration: Int = 0
    @State private var hasBootstrapped: Bool = false

    private var userColor: PieceColor { course.side.pieceColor }
    private var isGameOver: Bool { resultString != "*" }
    private var isUserTurn: Bool { !isGameOver && !isThinking && board.turn == userColor }

    private var targetLine: OpeningLine? {
        guard !course.lines.isEmpty else { return nil }
        return course.lines[max(0, min(selectedLineIndex, course.lines.count - 1))]
    }

    private var activeBookSelection: BotOpeningSelection {
        if sparAnyLine {
            return .course(courseId: course.id, lineId: nil)
        }
        return .course(courseId: course.id, lineId: targetLine?.id)
    }

    private var lastMoveHighlight: (from: Square, to: Square)? {
        guard let last = moveHistory.last else { return nil }
        return (last.from, last.to)
    }

    var body: some View {
        VStack(spacing: 11) {
            // 1. Variation Switcher Bar (supports Any Line or specific variation)
            OpeningVariationSwitcherBar(
                course: course,
                selectedLineIndex: $selectedLineIndex,
                includeAnyOption: true,
                sparAnyLine: $sparAnyLine,
                surfaceStyle: store.surfaceStyle,
                recallProvider: recallProvider
            ) {
                resetSparGame(speakPrompt: otbController.isActive)
            }

            // 2. Compact Spar Setup Bar (Bot Strength + Start Mode + Eval Toggle)
            HStack(spacing: 8) {
                Button {
                    showingBotPicker = true
                    store.triggerHaptic(.move)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: botProfile.sfSymbol)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.brillyTeal)
                        Text("\(botProfile.shortName) (\(botProfile.eloLabel))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                    .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())

                Picker("Start", selection: $startMode) {
                    ForEach(SparStartMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: startMode) { _, _ in
                    if startMode == .fromTabiya && sparAnyLine {
                        sparAnyLine = false
                    }
                    resetSparGame(speakPrompt: otbController.isActive)
                }
            }

            // 3. Live Book / Opening Telemetry Strip
            HStack(spacing: 8) {
                if isThinking {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(BrillyPalette.brillyTeal)
                } else {
                    Image(systemName: isGameOver ? "flag.checkered" : (inBook ? "book.fill" : "flame.fill"))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(bookStatusTint)
                }
                Text(bookStatusText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrillyPalette.inkPrimary)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Button {
                    withAnimation(.snappy(duration: 0.2)) { showEvalBar.toggle() }
                    store.triggerHaptic(.move)
                } label: {
                    Text(showEvalBar ? liveScore.display : "Eval")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(showEvalBar ? BrillyPalette.brillyTeal : BrillyPalette.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .brillySurface(store.surfaceStyle, cornerRadius: 14, tint: bookStatusTint)

            if showEvalBar {
                EvalBarView(score: liveScore, orientation: userColor)
            }

            // 4. Interactive Chessboard
            InteractiveChessBoardView(
                board: board,
                orientation: userColor,
                theme: store.effectiveBoardTheme,
                surfaceStyle: store.surfaceStyle,
                interactive: isUserTurn,
                lastMove: lastMoveHighlight,
                arrows: hintArrow.map { [$0] } ?? []
            ) { move in
                handleUserSparMove(move, fromVoice: false)
            }

            // 5. Compact Move Tape
            if !moveHistory.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(moveHistory) { item in
                                let isW = item.id % 2 == 1
                                let num = (item.id + 1) / 2
                                Text(isW ? "\(num). \(item.san)" : item.san)
                                    .font(.caption2.monospacedDigit().weight(item.wasBook ? .bold : .medium))
                                    .foregroundStyle(item.wasBook ? BrillyPalette.brillyTeal : BrillyPalette.inkPrimary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4)
                                    .background(
                                        Capsule().fill(item.wasBook ? BrillyPalette.brillyTeal.opacity(0.14) : Color.white.opacity(0.07))
                                    )
                                    .id(item.id)
                            }
                        }
                    }
                    .onChange(of: moveHistory.count) { _, newCount in
                        if newCount > 0 {
                            withAnimation(.easeOut(duration: 0.16)) {
                                proxy.scrollTo(newCount, anchor: .trailing)
                            }
                        }
                    }
                }
            }

            // 6. Action Controls
            HStack(spacing: 8) {
                Button {
                    takebackSparMove(announceOTB: false)
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.inkPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.warpPurple)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
                .disabled(moveHistory.isEmpty || isThinking)
                .opacity((moveHistory.isEmpty || isThinking) ? 0.45 : 1.0)

                Button {
                    requestSparHint(speakViaOTB: otbController.isActive)
                } label: {
                    Label("Hint", systemImage: "lightbulb.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.goldAmber)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.goldAmber)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
                .disabled(!isUserTurn)
                .opacity(isUserTurn ? 1.0 : 0.45)

                Button {
                    resetSparGame(speakPrompt: otbController.isActive)
                    store.triggerHaptic(.move)
                } label: {
                    Label("Restart", systemImage: "arrow.counterclockwise")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
            }

            if moveHistory.count >= 4 {
                Button {
                    analyzeSparGame()
                } label: {
                    Label("Analyze Spar Game in Review (!! / ??)", systemImage: "sparkles")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
            }
        }
        .onAppear {
            if !hasBootstrapped {
                hasBootstrapped = true
                resetSparGame(speakPrompt: false)
            }
            if isActiveTab {
                bindOTBHandler()
            }
        }
        .onChange(of: isActiveTab) { _, active in
            if active {
                bindOTBHandler()
            } else {
                stopTasks()
            }
        }
        .onChange(of: otbController.isActive) { _, active in
            if active && isActiveTab {
                bindOTBHandler()
            }
        }
        .onDisappear {
            stopTasks()
        }
        .sheet(isPresented: $showingBotPicker) {
            BotProfilePickerSheet(
                title: "Choose Sparring Bot",
                selected: $botProfile,
                hasProAccess: store.hasProAccess,
                surfaceStyle: store.surfaceStyle
            ) { lockedBot in
                showingBotPicker = false
                store.openProPaywall(feature: "\(lockedBot.displayName) (\(lockedBot.eloLabel) Elo)")
            }
        }
    }

    // MARK: - OTB Voice Integration

    private func bindOTBHandler() {
        otbController.onTranscript = { transcript in
            handleVoiceTranscript(transcript)
        }
        otbController.shouldAutoResumeListening = isUserTurn
    }

    func repeatLastMoveForOTB() {
        guard otbController.isActive else { return }
        if let last = moveHistory.last {
            let sideWord = (last.id % 2 == 1) ? "White" : "Black"
            let spoken = MoveSpeechFormatter.speakableMove(san: last.san)
            otbController.speak("Last move, \(sideWord) played \(spoken)", resumeListeningAfter: isUserTurn)
        } else {
            otbController.speak("Starting position. Your move as \(userColor.displayName).", resumeListeningAfter: isUserTurn)
        }
    }

    private func handleVoiceTranscript(_ transcript: String) {
        let parsed = SpokenMoveParser.parse(transcript: transcript, on: board)
        switch parsed {
        case .command(.repeatLastMove):
            repeatLastMoveForOTB()
        case .command(.undo):
            takebackSparMove(announceOTB: true)
        case .command(.evaluation):
            let evalSpeech = MoveSpeechFormatter.speakableEvaluation(liveScore)
            otbController.speak(evalSpeech, resumeListeningAfter: isUserTurn)
        case .command(.hint):
            requestSparHint(speakViaOTB: true)
        case .move(let move, san: _):
            guard isUserTurn else { return }
            handleUserSparMove(move, fromVoice: true)
        case .ambiguous:
            store.triggerHaptic(.error)
            otbController.speak("Ambiguous move, specify file or rank", resumeListeningAfter: isUserTurn)
        case .unrecognized:
            store.triggerHaptic(.error)
            otbController.speak("Illegal move, try again", resumeListeningAfter: isUserTurn)
        }
    }

    // MARK: - Sparring Engine & Book Tracking

    private func stopTasks() {
        gameGeneration &+= 1
        botTask?.cancel()
        botTask = nil
        hintTask?.cancel()
        hintTask = nil
        isThinking = false
    }

    private func resetSparGame(speakPrompt: Bool) {
        stopTasks()
        board = ChessBoard()
        moveHistory = []
        positionCounts = [board.positionKey: 1]
        liveScore = ChessMath.buildEngineScore(cpWhite: 0)
        resultString = "*"
        hintArrow = nil
        inBook = true

        if startMode == .fromTabiya, let line = targetLine {
            // Fast-forward through the variation moves so user immediately spars the middlegame!
            for san in line.moves {
                if let applied = try? board.apply(san: san) {
                    positionCounts[board.positionKey, default: 0] += 1
                    moveHistory.append(SparMoveRecord(
                        id: moveHistory.count + 1,
                        san: applied.san,
                        uci: applied.move.uci,
                        from: applied.move.from,
                        to: applied.move.to,
                        afterFen: board.fen,
                        wasBook: true,
                        evalScore: nil
                    ))
                }
            }
            inBook = false
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Tabiya reached (\(line.title)) — play on vs \(botProfile.shortName)!"
            if board.turn != userColor {
                triggerBotSparReply()
            } else if speakPrompt && otbController.isActive {
                otbController.speak("Tabiya ready. Your turn as \(userColor.displayName).", resumeListeningAfter: true)
            }
        } else {
            bookStatusTint = BrillyPalette.brillyTeal
            let label = sparAnyLine ? course.name : (targetLine?.title ?? course.name)
            bookStatusText = "Play into \(label) as \(userColor.displayName) vs \(botProfile.shortName)."
            if userColor == .black {
                triggerBotSparReply()
            } else if speakPrompt && otbController.isActive {
                otbController.speak("Sparring \(course.name). Your move as White.", resumeListeningAfter: true)
            }
        }
    }

    /// Returns the expected next book SAN(s) from the active course/line for the current `sanHistory`.
    private func matchingBookNextSans(after sanHistory: [String]) -> [String] {
        let candidateLines: [OpeningLine] = sparAnyLine ? course.lines : (targetLine.map { [$0] } ?? course.lines)
        var hits: [String] = []
        for line in candidateLines {
            guard sanHistory.count < line.moves.count else { continue }
            var prefixOK = true
            for i in 0..<sanHistory.count {
                if normalizeSan(line.moves[i]) != normalizeSan(sanHistory[i]) {
                    prefixOK = false
                    break
                }
            }
            if prefixOK {
                let nextSan = line.moves[sanHistory.count]
                if !hits.contains(nextSan) { hits.append(nextSan) }
            }
        }
        return hits
    }

    private func normalizeSan(_ san: String) -> String {
        san.replacingOccurrences(of: "+", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "?", with: "")
    }

    private func handleUserSparMove(_ move: ChessMove, fromVoice: Bool) {
        guard isUserTurn else { return }
        hintTask?.cancel()
        hintArrow = nil

        let prevHistory = moveHistory.map(\.san)
        let expectedBook = matchingBookNextSans(after: prevHistory)

        guard let applied = try? board.apply(move) else { return }
        let matchedBook = expectedBook.contains(where: { normalizeSan($0) == normalizeSan(applied.san) })
        let wasInBook = inBook && matchedBook

        if inBook && !expectedBook.isEmpty && !matchedBook {
            inBook = false
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Left book with \(applied.san) (book was \(expectedBook.first ?? "")) — playing on vs \(botProfile.shortName)!"
        } else if inBook && matchedBook {
            let nextExpected = matchingBookNextSans(after: prevHistory + [applied.san])
            if nextExpected.isEmpty {
                inBook = false
                bookStatusTint = Color(hex: 0x22C55E)
                bookStatusText = "Opening line complete! Now play out the middlegame vs \(botProfile.shortName)."
            } else {
                bookStatusTint = BrillyPalette.brillyTeal
                bookStatusText = "In Book ✓ · \(applied.san) (Ply \(moveHistory.count + 1))"
            }
        }

        appendMoveRecord(move: move, san: applied.san, wasBook: wasInBook, evalScore: nil)

        if isGameOver {
            if otbController.isActive {
                otbController.speak(bookStatusText, resumeListeningAfter: false)
            }
            return
        }

        if otbController.isActive {
            otbController.pauseListening()
        }
        triggerBotSparReply()
    }

    private func triggerBotSparReply() {
        guard !isGameOver && board.turn != userColor else { return }
        stopTasks()
        let gen = gameGeneration
        let curBoard = board
        let sanHist = moveHistory.map(\.san)
        let seen = positionCounts
        let bot = botProfile
        let courses = store.allCourses
        let nnue = store.engine
        let swift = localSwiftEngine
        let selection = activeBookSelection

        isThinking = true
        botTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard !Task.isCancelled && self.gameGeneration == gen else { return }

            // Use `guideOpponentOpening: true` so the bot ALWAYS follows the chosen course's opponent moves while in book!
            let decision = await BotArenaEngine.chooseMove(
                board: curBoard,
                sanHistory: sanHist,
                profile: bot,
                openingSelection: .freePlay,
                opponentOpeningSelection: selection,
                guideOpponentOpening: true,
                courses: courses,
                seenPositionCounts: seen,
                nnueEngine: nnue,
                swiftEngine: swift
            )
            guard !Task.isCancelled && self.gameGeneration == gen else { return }
            self.isThinking = false

            guard let decision else {
                self.evaluateGameOver()
                return
            }

            let isBookReply: Bool = {
                if case .openingBook = decision.source { return true }
                return false
            }()

            guard let applied = try? self.board.apply(decision.move) else { return }
            let nextUserBook = self.matchingBookNextSans(after: sanHist + [applied.san])
            if isBookReply {
                self.inBook = true
                self.bookStatusTint = BrillyPalette.brillyTeal
                self.bookStatusText = nextUserBook.isEmpty
                    ? "Line complete after \(applied.san)! Play out the position vs \(bot.shortName)."
                    : "In Book ✓ · Bot played \(applied.san) — your move!"
                if nextUserBook.isEmpty {
                    self.inBook = false
                    self.bookStatusTint = Color(hex: 0x22C55E)
                }
            } else {
                self.inBook = false
                self.bookStatusTint = BrillyPalette.goldAmber
                self.bookStatusText = "\(bot.shortName) played \(applied.san) · Out of book — play on!"
            }

            self.appendMoveRecord(move: decision.move, san: applied.san, wasBook: isBookReply, evalScore: decision.evalScore)

            if self.otbController.isActive {
                let spokenMove = MoveSpeechFormatter.speakableMove(san: applied.san)
                if self.isGameOver {
                    self.otbController.speak("\(spokenMove). \(self.bookStatusText)", resumeListeningAfter: false)
                } else {
                    self.otbController.speak(spokenMove, resumeListeningAfter: true)
                }
            }
        }
    }

    private func appendMoveRecord(move: ChessMove, san: String, wasBook: Bool, evalScore: EngineScore?) {
        let ply = moveHistory.count + 1
        positionCounts[board.positionKey, default: 0] += 1
        if let evalScore { liveScore = evalScore }
        moveHistory.append(SparMoveRecord(
            id: ply,
            san: san,
            uci: move.uci,
            from: move.from,
            to: move.to,
            afterFen: board.fen,
            wasBook: wasBook,
            evalScore: evalScore
        ))
        store.triggerHaptic(board.isInCheck() ? .success : .move)
        evaluateGameOver()
    }

    private func evaluateGameOver() {
        switch board.outcome {
        case .checkmate(let winner):
            resultString = winner == .white ? "1-0" : "0-1"
            bookStatusTint = winner == userColor ? Color(hex: 0x22C55E) : BrillyPalette.blunderRose
            bookStatusText = winner == userColor ? "Checkmate! You beat \(botProfile.shortName)!" : "Checkmate — \(botProfile.shortName) wins."
            liveScore = ChessMath.buildEngineScore(cpWhite: winner == .white ? 10000 : -10000, mateWhite: 0, isCheckmate: true, winnerColor: winner)
            store.triggerHaptic(.success)
        case .stalemate:
            resultString = "1/2-1/2"
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Draw by stalemate."
            liveScore = ChessMath.buildEngineScore(cpWhite: 0)
        case .insufficientMaterial:
            resultString = "1/2-1/2"
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Draw by insufficient material."
            liveScore = ChessMath.buildEngineScore(cpWhite: 0)
        case .fiftyMoveRule:
            resultString = "1/2-1/2"
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Draw by 50-move rule."
            liveScore = ChessMath.buildEngineScore(cpWhite: 0)
        case .ongoing:
            if (positionCounts[board.positionKey] ?? 0) >= 3 {
                resultString = "1/2-1/2"
                bookStatusTint = BrillyPalette.goldAmber
                bookStatusText = "Draw by threefold repetition."
                liveScore = ChessMath.buildEngineScore(cpWhite: 0)
            }
        }
    }

    private func takebackSparMove(announceOTB: Bool) {
        guard !moveHistory.isEmpty && !isThinking else { return }
        stopTasks()
        hintArrow = nil
        let step = (board.turn == userColor && moveHistory.count >= 2) ? 2 : 1
        let targetCount = max(0, moveHistory.count - step)
        moveHistory = Array(moveHistory.prefix(targetCount))
        board = ChessBoard()
        positionCounts = [board.positionKey: 1]
        for rec in moveHistory {
            if let m = ChessMove(uci: rec.uci), (try? board.apply(m)) != nil {
                positionCounts[board.positionKey, default: 0] += 1
            }
        }
        resultString = "*"
        liveScore = moveHistory.last(where: { $0.evalScore != nil })?.evalScore ?? ChessMath.buildEngineScore(cpWhite: 0)
        inBook = !matchingBookNextSans(after: moveHistory.map(\.san)).isEmpty
        bookStatusTint = BrillyPalette.brillyTeal
        bookStatusText = "Took back move — your turn as \(userColor.displayName)."
        store.triggerHaptic(.move)

        if announceOTB && otbController.isActive {
            if let last = moveHistory.last {
                let spoken = MoveSpeechFormatter.speakableMove(san: last.san)
                otbController.speak("Move taken back. Back after \(spoken), your turn.", resumeListeningAfter: isUserTurn)
            } else {
                otbController.speak("Move taken back. Back to starting position, your turn.", resumeListeningAfter: isUserTurn)
            }
        }

        if board.turn != userColor && !isGameOver {
            triggerBotSparReply()
        }
    }

    private func requestSparHint(speakViaOTB: Bool) {
        guard isUserTurn else { return }
        hintTask?.cancel()

        // 1. If still in book, give the exact repertoire move immediately!
        let bookNext = matchingBookNextSans(after: moveHistory.map(\.san))
        if let san = bookNext.first {
            var temp = board
            if let applied = try? temp.apply(san: san) {
                hintArrow = BoardArrow(from: applied.move.from.algebraic, to: applied.move.to.algebraic, color: .best)
                bookStatusTint = BrillyPalette.goldAmber
                bookStatusText = "Book Hint: Play \(applied.san)"
                store.triggerHaptic(.move)
                if speakViaOTB && otbController.isActive {
                    otbController.speak("Book hint, \(MoveSpeechFormatter.speakableMove(san: applied.san))", resumeListeningAfter: true)
                }
                return
            }
        }

        // 2. Otherwise run fast local engine hint
        let fen = board.fen
        let swift = localSwiftEngine
        bookStatusText = "Calculating engine hint…"
        hintTask = Task { @MainActor in
            if let ev = try? await swift.analyze(fen: fen, depth: 5, multiPV: 1, maxTimeMs: 300),
               !Task.isCancelled,
               let m = ChessMove(uci: ev.bestMoveUci) {
                let san = ChessMath.uciLineToSAN(fen: fen, uciMoves: [m.uci], maxMoves: 1).first ?? m.uci
                hintArrow = BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)
                bookStatusTint = BrillyPalette.goldAmber
                bookStatusText = "Engine Hint: Consider \(san) (\(ev.score.display))"
                store.triggerHaptic(.move)
                if speakViaOTB && otbController.isActive {
                    otbController.speak("Consider \(MoveSpeechFormatter.speakableMove(san: san))", resumeListeningAfter: true)
                }
            }
        }
    }

    private func analyzeSparGame() {
        stopTasks()
        let sanMoves = moveHistory.map(\.san)
        guard !sanMoves.isEmpty else { return }
        let whiteName = userColor == .white ? (store.userHandles.first ?? "You") : botProfile.displayName
        let blackName = userColor == .black ? (store.userHandles.first ?? "You") : botProfile.displayName
        let record = BotArenaEngine.buildGameRecord(
            sanMoves: sanMoves,
            whiteName: whiteName,
            whiteElo: userColor == .white ? nil : botProfile.elo,
            blackName: blackName,
            blackElo: userColor == .black ? nil : botProfile.elo,
            resultString: resultString,
            userColor: userColor,
            openingHintName: course.name
        )
        store.openBotArenaGameInAnalyze(record)
        onOpenInAnalyze()
    }
}

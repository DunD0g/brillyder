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
        case fromMoveOne = "From Move 1"
        case fromTabiya = "End of Line"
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

    private struct SparToastBanner: Identifiable, Equatable {
        let id = UUID()
        let icon: String
        let title: String
        let subtitle: String
        let tint: Color
        let showUndoAction: Bool
    }

    @State private var localSwiftEngine = BrillyNativeEngine()
    @State private var botTask: Task<Void, Never>? = nil
    @State private var hintTask: Task<Void, Never>? = nil
    @State private var toastTask: Task<Void, Never>? = nil
    @State private var activeToast: SparToastBanner? = nil
    @State private var lastDeviationExpectedSan: String? = nil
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
                resetSparGame()
            }

            // 2. Compact Spar Setup Bar (Bot Strength + Start Mode + Eval Toggle)
            let isCompact = BrillyLayoutMetrics.isCompactWidth
            HStack(spacing: isCompact ? 6 : 8) {
                Button {
                    showingBotPicker = true
                    store.triggerHaptic(.move)
                } label: {
                    HStack(spacing: isCompact ? 4 : 6) {
                        Image(systemName: botProfile.sfSymbol)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.brillyTeal)
                        Text("\(botProfile.shortName) (\(botProfile.eloLabel))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.80)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                    }
                    .padding(.horizontal, isCompact ? 8 : 10)
                    .padding(.vertical, 8)
                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                    .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())

                Picker("Start", selection: $startMode) {
                    ForEach(SparStartMode.allCases) { m in
                        let title: String = {
                            guard isCompact else { return m.rawValue }
                            return m == .fromMoveOne ? "Move 1" : "Line End"
                        }()
                        Text(title).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: startMode) { _, _ in
                    if startMode == .fromTabiya && sparAnyLine {
                        sparAnyLine = false
                    }
                    resetSparGame()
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
                    Text(showEvalBar ? liveScore.display : (store.experienceMode == .simple ? "Score" : "Eval"))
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

            // 3b. Floating Toast Notification (Off-Book with 1-tap Undo, or Line Complete!)
            if let toast = activeToast {
                HStack(spacing: 10) {
                    Image(systemName: toast.icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(toast.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(toast.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                            .lineLimit(1)
                        Text(toast.subtitle)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 4)
                    if toast.showUndoAction && !moveHistory.isEmpty {
                        Button {
                            dismissToast()
                            takebackSparMove(allowWhileThinking: true)
                        } label: {
                            Text("Retry")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(toast.tint))
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        dismissToast()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(BrillyPalette.inkSecondary)
                            .padding(5)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss notice")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .brillySurface(store.surfaceStyle, cornerRadius: 14, tint: toast.tint)
                .transition(.move(edge: .top).combined(with: .opacity))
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
                handleUserSparMove(move)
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
                    takebackSparMove()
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
                    requestSparHint()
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
                    resetSparGame()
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
                resetSparGame()
            }
        }
        .onChange(of: isActiveTab) { _, active in
            if !active {
                stopTasks()
            } else if !isGameOver && board.turn != userColor && !isThinking {
                triggerBotSparReply()
            }
        }
        .onChange(of: botProfile) { _, newBot in
            if moveHistory.isEmpty && !isThinking {
                let label = sparAnyLine ? course.name : (targetLine?.title ?? course.name)
                bookStatusText = "Play into \(label) as \(userColor.displayName) vs \(newBot.shortName)."
            }
        }
        .onDisappear {
            stopTasks()
            toastTask?.cancel()
            toastTask = nil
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

    // MARK: - Sparring Engine & Book Tracking

    private func showToast(
        icon: String,
        title: String,
        subtitle: String,
        tint: Color,
        showUndoAction: Bool = false,
        durationSeconds: Double = 4.6
    ) {
        toastTask?.cancel()
        let banner = SparToastBanner(
            icon: icon,
            title: title,
            subtitle: subtitle,
            tint: tint,
            showUndoAction: showUndoAction
        )
        withAnimation(.snappy(duration: 0.24)) {
            activeToast = banner
        }
        let bannerId = banner.id
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(durationSeconds * 1000)))
            guard !Task.isCancelled, self.activeToast?.id == bannerId else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.activeToast = nil
            }
        }
    }

    private func dismissToast() {
        toastTask?.cancel()
        toastTask = nil
        withAnimation(.easeOut(duration: 0.18)) {
            activeToast = nil
        }
    }

    private func stopTasks() {
        gameGeneration &+= 1
        botTask?.cancel()
        botTask = nil
        hintTask?.cancel()
        hintTask = nil
        isThinking = false
    }

    private func resetSparGame() {
        stopTasks()
        dismissToast()
        lastDeviationExpectedSan = nil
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
            bookStatusTint = Color(hex: 0x22C55E)
            bookStatusText = "Line complete (\(line.title)) — now playing vs \(botProfile.shortName) (\(botProfile.eloLabel))."
            evaluateGameOver()
            if !isGameOver {
                showToast(
                    icon: "checkmark.seal.fill",
                    title: "End of Opening Line",
                    subtitle: "Now sparring free middlegame vs \(botProfile.shortName) (\(botProfile.eloLabel)).",
                    tint: Color(hex: 0x22C55E)
                )
                if board.turn != userColor {
                    triggerBotSparReply()
                }
            }
        } else {
            bookStatusTint = BrillyPalette.brillyTeal
            let label = sparAnyLine ? course.name : (targetLine?.title ?? course.name)
            bookStatusText = "Play into \(label) as \(userColor.displayName) vs \(botProfile.shortName)."
            if userColor == .black {
                triggerBotSparReply()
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

    private func handleUserSparMove(_ move: ChessMove) {
        guard isUserTurn else { return }
        hintTask?.cancel()
        hintArrow = nil

        let prevHistory = moveHistory.map(\.san)
        let expectedBook = matchingBookNextSans(after: prevHistory)

        guard let applied = try? board.apply(move) else { return }
        let matchedBook = expectedBook.contains(where: { normalizeSan($0) == normalizeSan(applied.san) })
        let wasInBook = inBook && matchedBook
        var justLeftBook = false

        if inBook && !expectedBook.isEmpty && !matchedBook {
            let expectedStr = expectedBook.first ?? ""
            inBook = false
            justLeftBook = true
            lastDeviationExpectedSan = expectedStr
            bookStatusTint = BrillyPalette.goldAmber
            bookStatusText = "Off book with \(applied.san) (line was \(expectedStr)) — playing vs \(botProfile.shortName)."
            showToast(
                icon: "arrow.triangle.branch",
                title: "Left Book · Played \(applied.san)",
                subtitle: "Book move was \(expectedStr) — now playing vs \(botProfile.shortName) (\(botProfile.eloLabel)).",
                tint: BrillyPalette.goldAmber,
                showUndoAction: true,
                durationSeconds: 5.5
            )
        } else if inBook && matchedBook {
            lastDeviationExpectedSan = nil
            let nextExpected = matchingBookNextSans(after: prevHistory + [applied.san])
            if nextExpected.isEmpty {
                inBook = false
                bookStatusTint = Color(hex: 0x22C55E)
                bookStatusText = "Opening line complete! Now playing vs \(botProfile.shortName) (\(botProfile.eloLabel))."
                if board.outcome == .ongoing {
                    showToast(
                        icon: "checkmark.seal.fill",
                        title: "Opening Line Complete!",
                        subtitle: "Now playing out the position vs \(botProfile.shortName) (\(botProfile.eloLabel)).",
                        tint: Color(hex: 0x22C55E),
                        durationSeconds: 4.8
                    )
                }
            } else {
                bookStatusTint = BrillyPalette.brillyTeal
                bookStatusText = "In Book ✓ · \(applied.san) (Move \(board.fullmoveNumber))"
            }
        } else {
            lastDeviationExpectedSan = nil
        }

        appendMoveRecord(move: move, san: applied.san, wasBook: wasInBook, evalScore: nil)

        if case .checkmate(let winner) = board.outcome, winner == userColor, wasInBook {
            store.triggerCelebration(.brilliant)
            showToast(
                icon: "crown.fill",
                title: "Trap Checkmate! (\(applied.san))",
                subtitle: "You executed the entire opening line cleanly!",
                tint: Color(hex: 0x22C55E),
                durationSeconds: 5.0
            )
        }

        if !isGameOver {
            triggerBotSparReply(delayMs: justLeftBook ? 620 : 360)
        }
    }

    private func triggerBotSparReply(delayMs: Int = 360) {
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
        let expectedBookSans = inBook ? matchingBookNextSans(after: sanHist) : []
        let preservedDeviationExpected = lastDeviationExpectedSan

        isThinking = true
        botTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(delayMs))
            guard !Task.isCancelled && self.gameGeneration == gen else { return }

            // 1. While still in book, STRICTLY play the selected opening line (or course branch) all the way
            //    to the very last move of the line (including 16-ply mating traps like Stafford 6.Bg5!).
            if !expectedBookSans.isEmpty,
               let chosenBookSan = expectedBookSans.randomElement(),
               let bookMove = try? curBoard.parseSAN(chosenBookSan),
               let applied = try? self.board.apply(bookMove) {
                self.isThinking = false
                let nextUserBook = self.matchingBookNextSans(after: sanHist + [applied.san])
                if nextUserBook.isEmpty {
                    self.inBook = false
                    self.bookStatusTint = Color(hex: 0x22C55E)
                    self.bookStatusText = "Line complete after \(applied.san)! Now playing vs \(bot.shortName) (\(bot.eloLabel))."
                    if self.board.outcome == .ongoing {
                        self.showToast(
                            icon: "checkmark.seal.fill",
                            title: "Opening Line Complete!",
                            subtitle: "\(bot.shortName) played \(applied.san) — now playing regular \(bot.eloLabel) moves!",
                            tint: Color(hex: 0x22C55E),
                            durationSeconds: 4.8
                        )
                    }
                } else {
                    self.inBook = true
                    self.bookStatusTint = BrillyPalette.brillyTeal
                    self.bookStatusText = "In Book ✓ · \(bot.shortName) played \(applied.san) — your move!"
                }
                self.appendMoveRecord(move: bookMove, san: applied.san, wasBook: true, evalScore: nil)
                return
            }

            // 2. Once the opening line is finished (or user deviated off-book), play regular engine moves at bot's Elo!
            let decision = await BotArenaEngine.chooseMove(
                board: curBoard,
                sanHistory: sanHist,
                profile: bot,
                openingSelection: .freePlay,
                opponentOpeningSelection: selection,
                guideOpponentOpening: false,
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

            guard let applied = try? self.board.apply(decision.move) else { return }
            self.inBook = false
            self.bookStatusTint = BrillyPalette.goldAmber
            if let expected = preservedDeviationExpected {
                // Keep the book hint readable right after a deviation instead of overwriting it in 0.1s!
                self.bookStatusText = "Off book (was \(expected)) · \(bot.shortName) played \(applied.san)"
            } else {
                self.bookStatusText = "\(bot.shortName) (\(bot.eloLabel)) played \(applied.san) — your move!"
            }

            self.appendMoveRecord(move: decision.move, san: applied.san, wasBook: false, evalScore: decision.evalScore)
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

    private func takebackSparMove(allowWhileThinking: Bool = false) {
        guard !moveHistory.isEmpty && (allowWhileThinking || !isThinking) else { return }
        stopTasks()
        dismissToast()
        lastDeviationExpectedSan = nil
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
        bookStatusText = inBook
            ? "Back in book ✓ — your turn as \(userColor.displayName)."
            : "Took back move — your turn as \(userColor.displayName)."
        store.triggerHaptic(.move)

        if board.turn != userColor && !isGameOver {
            triggerBotSparReply()
        }
    }

    private func requestSparHint() {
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
                return
            }
        }

        // 2. Otherwise run strong Renegade NNUE / Cloud SF16 engine hint
        let fen = board.fen
        bookStatusText = "Calculating NNUE hint…"
        hintTask = Task { @MainActor in
            if let snap = await store.computeExploreHintEval(fen: fen, multiPV: 1),
               !Task.isCancelled,
               let m = ChessMove(uci: snap.eval.bestMoveUci) {
                let san = ChessMath.uciLineToSAN(fen: fen, uciMoves: [m.uci], maxMoves: 1).first ?? m.uci
                hintArrow = BoardArrow(from: m.from.algebraic, to: m.to.algebraic, color: .best)
                bookStatusTint = BrillyPalette.goldAmber
                bookStatusText = "\(snap.badgeLabel) Hint: Consider \(san) (\(snap.eval.score.display))"
                store.triggerHaptic(.move)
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

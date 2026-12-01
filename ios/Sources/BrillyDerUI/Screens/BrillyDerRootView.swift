import SwiftUI
import StoreKit
import BrillyDerCore

public struct BrillyDerRootView: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reviewPromptTask: Task<Void, Never>? = nil
    @State private var logoTapPop: Bool = false

    public init() {}

    public var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            CosmicVoidBackdrop(style: store.surfaceStyle)

            TabView(selection: $bindableStore.selectedTab) {
                NavigationStack {
                    TrainTabView()
                        .toolbar { cockpitToolbar }
                }
                .tabItem {
                    Label(BrillyTab.train.title, systemImage: BrillyTab.train.systemImage)
                }
                .tag(BrillyTab.train)
                .brillyTabBarChrome(store.surfaceStyle)

                NavigationStack {
                    GamesTabView()
                        .toolbar { cockpitToolbar }
                }
                .tabItem {
                    Label(BrillyTab.games.title, systemImage: BrillyTab.games.systemImage)
                }
                .tag(BrillyTab.games)
                .brillyTabBarChrome(store.surfaceStyle)

                NavigationStack {
                    AnalyzeTabView()
                        .toolbar { cockpitToolbar }
                }
                .tabItem {
                    Label(BrillyTab.analyze.title, systemImage: BrillyTab.analyze.systemImage)
                }
                .tag(BrillyTab.analyze)
                .brillyTabBarChrome(store.surfaceStyle)

                NavigationStack {
                    OpeningsTabView()
                        .toolbar { cockpitToolbar }
                }
                .tabItem {
                    Label(BrillyTab.openings.title, systemImage: BrillyTab.openings.systemImage)
                }
                .tag(BrillyTab.openings)
                .brillyTabBarChrome(store.surfaceStyle)

                NavigationStack {
                    InsightsTabView()
                        .toolbar { cockpitToolbar }
                }
                .tabItem {
                    Label(BrillyTab.insights.title, systemImage: BrillyTab.insights.systemImage)
                }
                .tag(BrillyTab.insights)
                .brillyTabBarChrome(store.surfaceStyle)
            }
            .tint(BrillyPalette.brillyTeal)

            if store.isShowingLaunchOverlay && store.hasCompletedOnboarding {
                BrillyLaunchTransitionOverlay(
                    statusText: store.launchOverlayStatusText,
                    surfaceStyle: store.surfaceStyle
                ) {
                    withAnimation(.easeOut(duration: 0.34)) {
                        store.dismissLaunchOverlay()
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 1.03)))
                .zIndex(99)
                .task {
                    // Hold long enough for the full !! Brilliant + Blunder ?? -> Brilly/Der morph + calm read
                    try? await Task.sleep(for: .milliseconds(4600))
                    withAnimation(.easeOut(duration: 0.42)) {
                        store.dismissLaunchOverlay()
                    }
                }
            }
        }
        .animation(.easeOut(duration: 0.34), value: store.isShowingLaunchOverlay)
        // Safe-area-aware floating HUD banners
        .overlay(alignment: .top) {
            if let celebration = store.activeCelebration {
                AlienCelebrationBanner(event: celebration, surfaceStyle: store.surfaceStyle) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        store.dismissCelebration()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 52)
            }
        }
        // Position persistent Batch Scan pill cleanly above the tab bar so it never covers large navigation titles
        .overlay(alignment: .bottom) {
            if store.isBatchAnalyzing && store.selectedTab != .games {
                globalBatchPill
                    .padding(.horizontal, 16)
                    .padding(.bottom, 70)
            }
        }
        .environment(\.brillyPieceSet, store.effectivePieceSet)
        .environment(\.brillyShowCoordinates, store.showBoardCoordinates)
        .sheet(isPresented: $bindableStore.showingSettings) {
            CockpitSettingsSheet()
                .environment(store)
                .environment(\.brillyPieceSet, store.effectivePieceSet)
                .environment(\.brillyShowCoordinates, store.showBoardCoordinates)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $bindableStore.showingVault) {
            BrillyVaultSheet(initialTab: store.vaultInitialTab)
                .environment(store)
                .environment(\.brillyPieceSet, store.effectivePieceSet)
                .environment(\.brillyShowCoordinates, store.showBoardCoordinates)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $bindableStore.showingProPaywall) {
            BrillyProPaywallSheet(highlightedFeature: store.proPaywallFeature)
                .environment(store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $bindableStore.showingWelcomeGuide, onDismiss: {
            if !store.hasCompletedOnboarding {
                store.completeOnboarding()
            }
        }) {
            BrillyWelcomeGuideSheet()
                .environment(store)
                .environment(\.brillyPieceSet, store.effectivePieceSet)
                .environment(\.brillyShowCoordinates, store.showBoardCoordinates)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: store.pendingReviewRequestVersion) { _, _ in
            attemptPendingReviewPrompt()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                attemptPendingReviewPrompt()
            } else {
                reviewPromptTask?.cancel()
                reviewPromptTask = nil
            }
        }
        .onChange(of: store.showingSettings) { _, showing in
            if showing { store.dismissCelebration() }
            attemptPendingReviewPrompt()
        }
        .onChange(of: store.showingVault) { _, showing in
            if showing { store.dismissCelebration() }
            attemptPendingReviewPrompt()
        }
        .onChange(of: store.showingProPaywall) { _, showing in
            if showing { store.dismissCelebration() }
            attemptPendingReviewPrompt()
        }
        .onChange(of: store.showingWelcomeGuide) { _, showing in
            if showing { store.dismissCelebration() }
            attemptPendingReviewPrompt()
        }
        .onChange(of: store.selectedTab) { _, newTab in
            store.dismissCelebration()
            if newTab == .analyze && !store.hasPinnedManualGameSelection {
                store.autoLoadLatestGameIfAppropriate(switchToAnalyze: false)
            }
        }
    }

    private func attemptPendingReviewPrompt() {
        reviewPromptTask?.cancel()
        reviewPromptTask = nil
        guard scenePhase == .active,
              let version = store.pendingReviewRequestVersion,
              !store.showingSettings,
              !store.showingVault,
              !store.showingProPaywall,
              !store.showingWelcomeGuide else { return }
        reviewPromptTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled,
                  scenePhase == .active,
                  store.pendingReviewRequestVersion == version,
                  !store.showingSettings,
                  !store.showingVault,
                  !store.showingProPaywall,
                  !store.showingWelcomeGuide else { return }
            store.markReviewPrompted(version: version)
            requestReview()
        }
    }

    private var globalBatchPill: some View {
        let pct = Int((store.batchProgress * 100).rounded())
        return HStack(spacing: 10) {
            Button {
                store.selectedTab = .games
            } label: {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(BrillyPalette.brillyTeal)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.copy(cosmic: "Batch Scan · \(pct)%", classic: "Batch Analyzing · \(pct)%"))
                            .font(.caption.monospacedDigit().weight(.bold))
                            .contentTransition(.numericText())
                            .animation(.snappy(duration: 0.2), value: pct)
                            .foregroundStyle(BrillyPalette.brillyTeal)
                        Text(store.batchCurrentLabel)
                            .font(.caption2)
                            .foregroundStyle(BrillyPalette.inkSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Button {
                store.cancelBatchAnalysis()
            } label: {
                Text("Stop")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(BrillyPalette.blunderRose)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(BrillyPalette.blunderRose.opacity(0.18)))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .brillySurface(store.surfaceStyle, cornerRadius: 16, tint: BrillyPalette.brillyTeal)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ToolbarContentBuilder
    private var cockpitToolbar: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .topBarLeading) {
            Button {
                withAnimation(.snappy) {
                    store.selectedTab = .train
                    store.selectedTrainMode = .daily
                }
                store.logoMorphTrigger &+= 1
                withAnimation(.spring(response: 0.26, dampingFraction: 0.55)) {
                    logoTapPop = true
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(260))
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                        logoTapPop = false
                    }
                }
                store.triggerHaptic(.move)
            } label: {
                BrillyLogoMark(size: 30, circular: true)
                    .scaleEffect(logoTapPop ? 1.16 : 1.0)
                    .rotationEffect(.degrees(logoTapPop ? -8 : 0))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("BrillyDer Home")
            .accessibilityHint("Navigates to Train and plays the Brilliant plus Blunder logo animation")
        }
        #else
        ToolbarItem(placement: .navigation) {
            Button {
                store.selectedTab = .train
                store.selectedTrainMode = .daily
                store.logoMorphTrigger &+= 1
            } label: {
                BrillyLogoMark(size: 28, circular: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("BrillyDer Home")
        }
        #endif

        if store.dailyStreakDays > 0 {
            ToolbarItem(placement: .automatic) {
                Button {
                    store.selectedTrainMode = .daily
                    store.selectedTab = .train
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.goldAmber)
                        Text("\(store.dailyStreakDays)d")
                            .font(.caption.monospacedDigit().weight(.black))
                            .contentTransition(.numericText())
                            .foregroundStyle(BrillyPalette.goldAmber)
                    }
                }
                .accessibilityLabel("Daily training streak")
                .accessibilityValue("\(store.dailyStreakDays) days")
            }
        }

        ToolbarItem(placement: .automatic) {
            Button {
                store.openVault(tab: .brilliant)
            } label: {
                HStack(spacing: 4) {
                    Text("!!")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                    Text("\(store.vaultCollection.headlineBrilliantCount)")
                        .font(.caption.monospacedDigit().weight(.black))
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.22), value: store.vaultCollection.headlineBrilliantCount)
                        .foregroundStyle(BrillyPalette.inkPrimary)
                }
            }
            .accessibilityLabel(store.copy(cosmic: "Brilly Vault", classic: "Trophy Vault"))
            .accessibilityValue("\(store.vaultCollection.headlineBrilliantCount) brilliant moves")
        }

        ToolbarItem(placement: .automatic) {
            Button {
                store.showingSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrillyPalette.inkPrimary)
            }
            .accessibilityLabel(store.copy(cosmic: "Cockpit Settings", classic: "Settings"))
        }
    }
}

private struct BrillyLaunchTransitionOverlay: View {
    let statusText: String
    let surfaceStyle: SurfaceStyle
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulseExpanded: Bool = false
    @State private var logoEntered: Bool = false

    var body: some View {
        ZStack {
            CosmicVoidBackdrop(style: surfaceStyle)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [
                                    BrillyPalette.brillyTeal.opacity(pulseExpanded ? 0.22 : 0.08),
                                    BrillyPalette.blunderRose.opacity(pulseExpanded ? 0.16 : 0.05),
                                    BrillyPalette.brillyTeal.opacity(pulseExpanded ? 0.22 : 0.08),
                                ],
                                center: .center
                            )
                        )
                        .frame(width: pulseExpanded ? 124 : 90, height: pulseExpanded ? 124 : 90)
                        .blur(radius: 14)

                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    BrillyPalette.brillyTeal.opacity(pulseExpanded ? 0.55 : 0.18),
                                    BrillyPalette.blunderRose.opacity(pulseExpanded ? 0.45 : 0.15),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                        .frame(width: pulseExpanded ? 102 : 82, height: pulseExpanded ? 102 : 82)

                    BrillyLogoMark(size: 74, circular: true)
                        .scaleEffect(logoEntered || reduceMotion ? 1.0 : 0.86)
                        .opacity(logoEntered || reduceMotion ? 1.0 : 0.0)
                }

                BrillyOriginMorphWordmark(
                    fontSize: 32,
                    showOriginCaption: true,
                    interactiveReplay: false
                )

                (
                    Text("The place where ")
                        .foregroundStyle(BrillyPalette.inkSecondary)
                    + Text("blunders")
                        .fontWeight(.semibold)
                        .foregroundStyle(BrillyPalette.blunderRose.opacity(0.92))
                    + Text(" become ")
                        .foregroundStyle(BrillyPalette.inkSecondary)
                    + Text("brilliants")
                        .fontWeight(.semibold)
                        .foregroundStyle(BrillyPalette.brillyTeal)
                )
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)

                HStack(spacing: 8) {
                    if statusText == "Ready" {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.brillyTeal)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        ProgressView()
                            .controlSize(.small)
                            .tint(BrillyPalette.brillyTeal)
                    }
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                }
                .animation(.snappy(duration: 0.25), value: statusText)
                .padding(.top, 2)
            }
            .padding(24)
        }
        .overlay(alignment: .bottom) {
            Text("Tap anywhere to continue")
                .font(.caption2.weight(.medium))
                .foregroundStyle(BrillyPalette.inkSecondary.opacity(0.65))
                .padding(.bottom, 28)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onDismiss()
        }
        .onAppear {
            if !reduceMotion {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                    logoEntered = true
                }
                withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                    pulseExpanded = true
                }
            } else {
                logoEntered = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("BrillyDer — Brilliant plus Blunder. \(statusText)")
        .accessibilityHint("Tap to dismiss")
    }
}

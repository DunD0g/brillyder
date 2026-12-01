import SwiftUI
import Observation
import AVFoundation
import BrillyDerCore
#if canImport(Speech)
import Speech
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Sendable State & Delegate Bridge

public enum OTBVoiceState: Equatable, Sendable {
    case off
    case requestingPermission
    case listening
    case speaking
    case pausedTapToSpeak
    case permissionDenied(String)

    public var badgeLabel: String {
        switch self {
        case .off:                  return "Off"
        case .requestingPermission: return "Authorizing…"
        case .listening:            return "Listening…"
        case .speaking:             return "Speaking…"
        case .pausedTapToSpeak:     return "Tap to speak"
        case .permissionDenied:     return "Mic / Speech Off"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .off:                  return "headphones"
        case .requestingPermission: return "waveform.badge.magnifyingglass"
        case .listening:            return "mic.fill"
        case .speaking:             return "speaker.wave.2.fill"
        case .pausedTapToSpeak:     return "mic.slash.fill"
        case .permissionDenied:     return "exclamationmark.triangle.fill"
        }
    }
}

/// Swift 6-safe `AVSpeechSynthesizerDelegate` bridge that forwards utterances finishing back to `@MainActor`.
private final class OTBSpeechDelegateBridge: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let onFinished: @Sendable () -> Void

    init(onFinished: @escaping @Sendable () -> Void) {
        self.onFinished = onFinished
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinished()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        onFinished()
    }
}

// MARK: - @MainActor OTBVoiceController

/// Manages Over-the-Board (OTB) Eyes-Free voice I/O using `AVSpeechSynthesizer` + on-device `SFSpeechRecognizer`.
/// - Pauses/tears down the microphone tap whenever TTS speaks so the recognizer never hears its own output.
/// - Automatically resumes listening once `AVSpeechSynthesizerDelegate.didFinish` fires.
/// - Disables the iOS idle screen lock (`UIApplication.shared.isIdleTimerDisabled`) while active.
@Observable
@MainActor
public final class OTBVoiceController {
    public private(set) var isActive: Bool = false
    public private(set) var state: OTBVoiceState = .off
    public private(set) var liveTranscript: String = ""
    public private(set) var lastSpokenText: String = ""
    public private(set) var statusHint: String? = nil

    /// Set by the hosting view (Bot Arena or Openings) to receive finalized spoken transcripts.
    @ObservationIgnored public var onTranscript: (@MainActor (String) -> Void)?

    /// Controlled by the hosting view: true when it is the human's turn to speak a move or command.
    @ObservationIgnored public var shouldAutoResumeListening: Bool = true

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var synthDelegate: OTBSpeechDelegateBridge?
    @ObservationIgnored private var activeSpeechToken: Int = 0
    @ObservationIgnored private var isSpeakingNow: Bool = false

    #if canImport(Speech)
    @ObservationIgnored private var speechRecognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) ?? SFSpeechRecognizer()
    @ObservationIgnored private var audioEngine = AVAudioEngine()
    @ObservationIgnored private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var recognitionTask: SFSpeechRecognitionTask?
    @ObservationIgnored private var hasAudioTapInstalled: Bool = false
    #endif

    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var recognitionGeneration: Int = 0
    @ObservationIgnored private var lastDeliveredTranscript: String = ""
    @ObservationIgnored private var permissionTask: Task<Void, Never>?

    public init() {
        let bridge = OTBSpeechDelegateBridge { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleSpeechFinished()
            }
        }
        self.synthDelegate = bridge
        self.synthesizer.delegate = bridge
    }

    // MARK: - Public Lifecycle

    public func toggle(welcomeAnnouncement: String? = nil) {
        if isActive {
            deactivate()
        } else {
            activate(welcomeAnnouncement: welcomeAnnouncement)
        }
    }

    public func activate(welcomeAnnouncement: String? = nil) {
        guard !isActive else { return }
        isActive = true
        state = .requestingPermission
        liveTranscript = ""
        statusHint = nil
        setIdleTimerDisabled(true)

        permissionTask?.cancel()
        permissionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let granted = await self.requestPermissions()
            guard !Task.isCancelled, self.isActive else { return }

            if granted {
                self.configureAudioSession()
                if let welcome = welcomeAnnouncement, !welcome.isEmpty {
                    self.speak(welcome, resumeListeningAfter: self.shouldAutoResumeListening)
                } else if self.shouldAutoResumeListening {
                    self.startListening()
                } else {
                    self.state = .pausedTapToSpeak
                }
            } else {
                self.state = .permissionDenied("Allow Microphone & Speech Recognition in iOS Settings to speak moves.")
                // Still allow TTS-only feedback if welcomeAnnouncement was provided
                if let welcome = welcomeAnnouncement, !welcome.isEmpty {
                    self.speak(welcome, resumeListeningAfter: false)
                }
            }
        }
    }

    public func deactivate() {
        permissionTask?.cancel()
        permissionTask = nil
        debounceTask?.cancel()
        debounceTask = nil
        stopListeningInternal()
        isSpeakingNow = false
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isActive = false
        state = .off
        liveTranscript = ""
        statusHint = nil
        setIdleTimerDisabled(false)
        deactivateAudioSession()
    }

    /// Speaks `text` aloud using `AVSpeechSynthesizer`.
    /// Immediately pauses microphone recognition so TTS never loops back into `SFSpeechRecognizer`,
    /// then automatically restarts listening in `didFinish` when `resumeListeningAfter` is true.
    public func speak(_ text: String, resumeListeningAfter: Bool = true) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard isActive else { return }

        shouldAutoResumeListening = resumeListeningAfter
        lastSpokenText = trimmed
        liveTranscript = ""

        // Pause mic BEFORE speaking so TTS is never picked up by speech recognition
        stopListeningInternal()
        configureAudioSession()

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        activeSpeechToken &+= 1
        isSpeakingNow = true
        state = .speaking

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
        utterance.pitchMultiplier = 1.02
        utterance.postUtteranceDelay = 0.12
        synthesizer.speak(utterance)
    }

    /// Manually pauses listening (e.g. while an engine is thinking or user tapped the mic pill).
    public func pauseListening() {
        guard isActive else { return }
        stopListeningInternal()
        if !isSpeakingNow {
            state = .pausedTapToSpeak
        }
    }

    /// Manually starts or resumes microphone listening (e.g. "Tap to speak").
    public func resumeListening() {
        guard isActive else { return }
        if case .permissionDenied = state {
            // Re-try permission check in case the user enabled it in Settings
            activate(welcomeAnnouncement: nil)
            return
        }
        if isSpeakingNow {
            synthesizer.stopSpeaking(at: .immediate)
            isSpeakingNow = false
        }
        shouldAutoResumeListening = true
        startListening()
    }

    /// Re-speaks the last announcement or a custom move string.
    public func repeatText(_ fallback: String? = nil) {
        guard isActive else { return }
        if let fallback, !fallback.isEmpty {
            speak(fallback, resumeListeningAfter: shouldAutoResumeListening)
        } else if !lastSpokenText.isEmpty {
            speak(lastSpokenText, resumeListeningAfter: shouldAutoResumeListening)
        }
    }

    // MARK: - Synthesizer Completion

    private func handleSpeechFinished() {
        guard isActive else { return }
        // Ignore stale didCancel callbacks when a newer utterance immediately replaced the previous one
        if synthesizer.isSpeaking {
            return
        }
        isSpeakingNow = false

        if case .permissionDenied = state {
            return
        }

        if shouldAutoResumeListening {
            startListening()
        } else {
            state = .pausedTapToSpeak
        }
    }

    // MARK: - On-Device Speech Recognition Loop

    private func startListening() {
        guard isActive, !isSpeakingNow else { return }
        #if canImport(Speech)
        stopListeningInternal()

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            state = .pausedTapToSpeak
            statusHint = "Speech recognizer temporarily unavailable — tap to retry."
            return
        }

        configureAudioSession()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        // Contextual chess vocabulary hints dramatically improve accuracy on SAN squares & pieces!
        request.contextualStrings = [
            "Knight", "Bishop", "Rook", "Queen", "King", "Pawn",
            "takes", "captures", "castles kingside", "castles queenside",
            "castle short", "castle long", "promotes to Queen",
            "e4", "e5", "d4", "d5", "c4", "c5", "c6", "f4", "f5", "g6",
            "Nf3", "Nc3", "Nf6", "Nc6", "Bc4", "Bc5", "Bb5", "Bf5", "Bg5", "Bg7",
            "Repeat", "Say again", "Undo", "Take back", "Eval", "Evaluation", "Hint"
        ]

        recognitionRequest = request
        recognitionGeneration &+= 1
        let gen = recognitionGeneration
        lastDeliveredTranscript = ""
        liveTranscript = ""

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0 && format.channelCount > 0 else {
            state = .pausedTapToSpeak
            statusHint = "Audio input format unavailable — tap to speak."
            return
        }

        // Capture `request` locally — `SFSpeechAudioBufferRecognitionRequest.append` is thread-safe
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        hasAudioTapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            stopListeningInternal()
            state = .pausedTapToSpeak
            statusHint = "Mic start paused — tap to speak."
            return
        }

        state = .listening
        statusHint = nil

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let transcriptText = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let hasError = (error != nil)

            Task { @MainActor [weak self] in
                guard let self, self.isActive, self.recognitionGeneration == gen else { return }

                if let text = transcriptText, !text.isEmpty {
                    self.liveTranscript = text
                    if isFinal {
                        self.debounceTask?.cancel()
                        self.deliverTranscriptAndReset(text, generation: gen)
                        return
                    } else {
                        self.scheduleDebounceDelivery(text, generation: gen)
                    }
                }

                if hasError || isFinal {
                    // Apple's speech recognizer naturally times out after ~60s of silence — restart cleanly!
                    self.stopListeningInternal()
                    if self.isActive && !self.isSpeakingNow && self.shouldAutoResumeListening {
                        self.debounceTask = Task { @MainActor [weak self] in
                            try? await Task.sleep(for: .milliseconds(250))
                            guard !Task.isCancelled, let self, self.isActive, !self.isSpeakingNow, self.shouldAutoResumeListening else { return }
                            self.startListening()
                        }
                    } else if self.isActive && !self.isSpeakingNow {
                        self.state = .pausedTapToSpeak
                    }
                }
            }
        }
        #else
        state = .pausedTapToSpeak
        #endif
    }

    private func scheduleDebounceDelivery(_ text: String, generation gen: Int) {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            // 700ms pause lets multi-word moves like "Knight b to d 7" finish cleanly without cutting off
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled, let self, self.isActive, self.recognitionGeneration == gen else { return }
            self.deliverTranscriptAndReset(text, generation: gen)
        }
    }

    private func deliverTranscriptAndReset(_ text: String, generation gen: Int) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != lastDeliveredTranscript else { return }
        lastDeliveredTranscript = trimmed

        // Tear down current recognition buffer so old words never carry over into the next move
        stopListeningInternal()

        onTranscript?(trimmed)

        // If the handler didn't start speaking (e.g. silent move accepted) and still wants listening, restart cleanly
        if isActive && !isSpeakingNow && shouldAutoResumeListening {
            startListening()
        } else if isActive && !isSpeakingNow {
            state = .pausedTapToSpeak
        }
    }

    private func stopListeningInternal() {
        debounceTask?.cancel()
        debounceTask = nil
        recognitionGeneration &+= 1
        #if canImport(Speech)
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if hasAudioTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            hasAudioTapInstalled = false
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        #endif
    }

    // MARK: - Permissions & Audio Session

    private func requestPermissions() async -> Bool {
        #if os(iOS) && canImport(Speech)
        let speechOK: Bool = await withCheckedContinuation { cont in
            let current = SFSpeechRecognizer.authorizationStatus()
            if current == .authorized {
                cont.resume(returning: true)
            } else if current == .denied || current == .restricted {
                cont.resume(returning: false)
            } else {
                SFSpeechRecognizer.requestAuthorization { status in
                    cont.resume(returning: status == .authorized)
                }
            }
        }
        guard speechOK else { return false }

        let micOK: Bool = await AVAudioApplication.requestRecordPermission()
        return micOK
        #else
        return false
        #endif
    }

    private func configureAudioSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.defaultToSpeaker, .allowBluetooth, .duckOthers]
            )
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            // Non-fatal on simulator or restricted hardware
        }
        #endif
    }

    private func deactivateAudioSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func setIdleTimerDisabled(_ disabled: Bool) {
        #if canImport(UIKit)
        UIApplication.shared.isIdleTimerDisabled = disabled
        #endif
    }
}

// MARK: - Reusable OTB UI Components

/// Sleek dark/teal pill toggle for the top bar of Bot Arena and Openings sessions.
public struct OTBModeTogglePill: View {
    public let isActive: Bool
    public let state: OTBVoiceState
    public let surfaceStyle: SurfaceStyle
    public let action: () -> Void

    public init(
        isActive: Bool,
        state: OTBVoiceState,
        surfaceStyle: SurfaceStyle,
        action: @escaping () -> Void
    ) {
        self.isActive = isActive
        self.state = state
        self.surfaceStyle = surfaceStyle
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: isActive ? (state == .listening ? "waveform.circle.fill" : "headphones.circle.fill") : "headphones")
                    .font(.caption.weight(.bold))
                    .symbolEffect(.pulse, isActive: state == .listening || state == .speaking)
                Text("OTB")
                    .font(.caption.weight(.black))
                    .tracking(0.4)
            }
            .foregroundStyle(isActive ? BrillyPalette.voidBg : BrillyPalette.brillyTeal)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isActive ? BrillyPalette.brillyTeal : BrillyPalette.brillyTeal.opacity(0.14))
                    .overlay(
                        Capsule()
                            .strokeBorder(BrillyPalette.brillyTeal.opacity(isActive ? 0.9 : 0.35), lineWidth: 1)
                    )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(BrillyPressScaleStyle())
        .accessibilityLabel(isActive ? "Over-the-Board Eyes-Free Mode Active. Tap to turn off." : "Enable Over-the-Board Eyes-Free Mode")
    }
}

/// Compact OTB Eyes-Free status bar showing live voice state, transcript preview,
/// tap-to-speak toggle, and manual Repeat Last Move button.
public struct OTBStatusBar: View {
    public let controller: OTBVoiceController
    public let surfaceStyle: SurfaceStyle
    public let onRepeatLastMove: () -> Void

    public init(
        controller: OTBVoiceController,
        surfaceStyle: SurfaceStyle,
        onRepeatLastMove: @escaping () -> Void
    ) {
        self.controller = controller
        self.surfaceStyle = surfaceStyle
        self.onRepeatLastMove = onRepeatLastMove
    }

    private var tintColor: Color {
        switch controller.state {
        case .listening:            return BrillyPalette.brillyTeal
        case .speaking:             return BrillyPalette.warpPurpleText
        case .pausedTapToSpeak:     return BrillyPalette.goldAmber
        case .permissionDenied:     return BrillyPalette.blunderRose
        case .requestingPermission: return BrillyPalette.brillyTeal
        case .off:                  return BrillyPalette.inkSecondary
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                // Interactive Mic / State Button ("Tap to speak" or pause)
                Button {
                    if controller.state == .listening {
                        controller.pauseListening()
                    } else {
                        controller.resumeListening()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(tintColor)
                            .frame(width: 8, height: 8)
                            .opacity(controller.state == .listening || controller.state == .speaking ? 1.0 : 0.55)
                        Image(systemName: controller.state.sfSymbol)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(tintColor)
                        Text(controller.state.badgeLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BrillyPalette.inkPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(tintColor.opacity(0.14))
                            .overlay(Capsule().strokeBorder(tintColor.opacity(0.32), lineWidth: 1))
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())

                if !controller.liveTranscript.isEmpty {
                    Text("“\(controller.liveTranscript)”")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                } else {
                    Text("Say a move, “Repeat”, “Undo”, or “Eval”")
                        .font(.caption2)
                        .foregroundStyle(BrillyPalette.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                // Manual Repeat Last Move Button
                Button {
                    onRepeatLastMove()
                } label: {
                    Label("Repeat", systemImage: "arrow.counterclockwise.circle.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(BrillyPalette.brillyTeal)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(BrillyPalette.brillyTeal.opacity(0.14))
                                .overlay(Capsule().strokeBorder(BrillyPalette.brillyTeal.opacity(0.30), lineWidth: 1))
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(BrillyPressScaleStyle())
                .accessibilityLabel("Repeat Last Move")
            }

            if case .permissionDenied(let msg) = controller.state {
                Text(msg)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BrillyPalette.blunderRose)
            } else if let hint = controller.statusHint {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(BrillyPalette.goldAmber)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .brillySurface(surfaceStyle, cornerRadius: 14, tint: tintColor)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

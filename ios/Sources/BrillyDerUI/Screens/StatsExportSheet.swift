import SwiftUI
import UniformTypeIdentifiers
import BrillyDerCore
#if canImport(UIKit)
import UIKit
#endif

/// `Transferable` file wrapper so `ShareLink` exports a real named `.json` / `.md` / `.txt` file
/// (`brillyder-coach-snapshot-YYYY-MM-DD.json`) to AirDrop, Files, ChatGPT, Claude, or Gemini.
public struct CoachSnapshotTransferFile: Transferable, Sendable {
    public let filename: String
    public let content: String
    public let isJSON: Bool

    public init(filename: String, content: String, isJSON: Bool) {
        self.filename = filename
        self.content = content
        self.isJSON = isJSON
    }

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let dir = FileManager.default.temporaryDirectory
            let url = dir.appendingPathComponent(file.filename)
            try Data(file.content.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
        .exportingCondition { $0.isJSON }
        .suggestedFileName { $0.filename }

        FileRepresentation(exportedContentType: .plainText) { file in
            let dir = FileManager.default.temporaryDirectory
            let url = dir.appendingPathComponent(file.filename)
            try Data(file.content.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
        .exportingCondition { !$0.isJSON }
        .suggestedFileName { $0.filename }
    }
}

private struct StatsTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .plainText] }
    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents,
           let str = String(data: data, encoding: .utf8) {
            self.text = str
        } else {
            self.text = ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

/// Export Coach Snapshot Studio — compiles a diagnostic JSON (plus optional AI Coach Markdown prompt
/// or Plain Text summary) off the main thread, with 1-tap Copy to Clipboard and named-file ShareLink.
public struct StatsExportSheet: View {
    @Environment(BrillyAppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var options: StatsExportOptions
    @State private var renderedText: String = ""
    @State private var isGenerating: Bool = false
    @State private var copiedFeedback: Bool = false
    @State private var showingFileExporter: Bool = false
    @State private var exportStatusNotice: String? = nil
    @State private var copyResetTask: Task<Void, Never>? = nil

    public init(initialFormat: StatsExportFormat = .structuredJSON, anonymizeByDefault: Bool = false) {
        _options = State(initialValue: StatsExportOptions(
            format: initialFormat,
            minifyJSON: false,
            anonymizeNames: anonymizeByDefault
        ))
    }

    private var suggestedFilename: String {
        StatsExportService.suggestedFilename(for: options.format)
    }

    public var body: some View {
        let tokenCount = StatsExportService.estimatedTokenCount(for: renderedText)

        NavigationStack {
            ZStack {
                CosmicVoidBackdrop(style: store.surfaceStyle)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // 1. Format Picker Card
                        VStack(alignment: .leading, spacing: 10) {
                            Label("EXPORT FORMAT", systemImage: "doc.text.magnifyingglass")
                                .font(.caption.weight(.bold))
                                .tracking(0.9)
                                .foregroundStyle(BrillyPalette.brillyTeal)

                            Picker("Format", selection: $options.format) {
                                ForEach(StatsExportFormat.allCases) { fmt in
                                    Text(fmt.rawValue).tag(fmt)
                                }
                            }
                            .pickerStyle(.segmented)

                            Text(options.format.subtitle)
                                .font(.caption)
                                .foregroundStyle(BrillyPalette.inkSecondary)

                            if options.format == .structuredJSON {
                                Divider().overlay(Color.white.opacity(0.08))
                                Toggle(isOn: $options.minifyJSON) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("Compact Minified JSON")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(BrillyPalette.inkPrimary)
                                        Text("Saves ~35% LLM tokens when pasting into a chat prompt.")
                                            .font(.caption2)
                                            .foregroundStyle(BrillyPalette.inkSecondary)
                                    }
                                }
                                .tint(BrillyPalette.brillyTeal)
                            }
                        }
                        .padding(14)
                        .brillySurface(store.surfaceStyle, cornerRadius: 18, tint: BrillyPalette.brillyTeal)

                        // 2. Included Telemetry Toggles
                        VStack(alignment: .leading, spacing: 10) {
                            Text("DIAGNOSTIC PAYLOAD")
                                .font(.caption.weight(.bold))
                                .tracking(0.9)
                                .foregroundStyle(BrillyPalette.warpPurpleText)

                            Toggle(isOn: $options.includeMistakeExamples) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Critical Mistakes (FENs + Clock Context)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(BrillyPalette.inkPrimary)
                                    Text("Top 15 worst blunders/mistakes with eval before/after, time spent & clock left.")
                                        .font(.caption2)
                                        .foregroundStyle(BrillyPalette.inkSecondary)
                                }
                            }
                            .tint(BrillyPalette.brillyTeal)

                            Divider().overlay(Color.white.opacity(0.08))

                            Toggle(isOn: $options.includeRepertoireFsrs) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("FSRS Retention & Leeches")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(BrillyPalette.inkPrimary)
                                    Text("Due count, 1st-try retention %, and highest-lapse cards with FENs.")
                                        .font(.caption2)
                                        .foregroundStyle(BrillyPalette.inkSecondary)
                                }
                            }
                            .tint(BrillyPalette.brillyTeal)

                            Divider().overlay(Color.white.opacity(0.08))

                            Toggle(isOn: $options.includeRecentGamesLog) {
                                Text("Recent 25 Analyzed Games Log")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                            }
                            .tint(BrillyPalette.brillyTeal)

                            Divider().overlay(Color.white.opacity(0.08))

                            Toggle(isOn: $options.includeBrilliantHighlights) {
                                Text("Brilliant Move Highlights (!! + FENs)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                            }
                            .tint(BrillyPalette.brillyTeal)

                            Divider().overlay(Color.white.opacity(0.08))

                            Toggle(isOn: $options.anonymizeNames) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Anonymize Username")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(BrillyPalette.inkPrimary)
                                    Text("Replaces your handle with \"Player\" before sharing with an LLM.")
                                        .font(.caption2)
                                        .foregroundStyle(BrillyPalette.inkSecondary)
                                }
                            }
                            .tint(BrillyPalette.goldAmber)
                        }
                        .padding(14)
                        .brillySurface(store.surfaceStyle, cornerRadius: 18)

                        // 3. Token Budget Pill + One-Tap Copy & Share File
                        HStack(spacing: 8) {
                            if isGenerating {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(BrillyPalette.brillyTeal)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.brillyTeal)
                            }
                            Text(isGenerating ? "Compiling snapshot…" : "~\(tokenCount.formatted()) tokens · \(renderedText.count.formatted()) chars")
                                .font(.caption.monospacedDigit().weight(.bold))
                                .contentTransition(.numericText())
                                .foregroundStyle(BrillyPalette.inkPrimary)
                            Spacer()
                            Text("v1.1")
                                .font(.caption2.monospaced().weight(.bold))
                                .foregroundStyle(BrillyPalette.brillyTeal)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(BrillyPalette.brillyTeal.opacity(0.12)))

                        HStack(spacing: 10) {
                            Button {
                                copyToClipboard(renderedText)
                            } label: {
                                Label(
                                    copiedFeedback
                                        ? "Copied!"
                                        : (options.format == .structuredJSON ? "Copy Coach JSON" : "Copy \(options.format.rawValue)"),
                                    systemImage: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc.fill"
                                )
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(BrillyPalette.voidBg)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(copiedFeedback ? Color(hex: 0x22C55E) : BrillyPalette.brillyTeal))
                                .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                            .disabled(isGenerating || renderedText.isEmpty)

                            Button {
                                showingFileExporter = true
                            } label: {
                                Label("Save", systemImage: "folder.badge.plus")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(BrillyPalette.inkPrimary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.warpPurple)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                            .disabled(isGenerating || renderedText.isEmpty)
                        }

                        if !renderedText.isEmpty {
                            let transferFile = CoachSnapshotTransferFile(
                                filename: suggestedFilename,
                                content: renderedText,
                                isJSON: options.format == .structuredJSON
                            )
                            ShareLink(
                                item: transferFile,
                                preview: SharePreview(suggestedFilename, icon: Image(systemName: "doc.text.fill"))
                            ) {
                                Label("Share Coach Snapshot (.\(options.format.fileExtension))", systemImage: "square.and.arrow.up")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(BrillyPalette.brillyTeal)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .brillyGlassPill(store.surfaceStyle, tint: BrillyPalette.brillyTeal)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(BrillyPressScaleStyle())
                        }

                        if let notice = exportStatusNotice {
                            Text(notice)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BrillyPalette.brillyTeal)
                        }

                        // 4. Live Preview Card
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("LIVE PREVIEW")
                                    .font(.caption2.weight(.black))
                                    .tracking(0.9)
                                    .foregroundStyle(BrillyPalette.inkSecondary)
                                Spacer()
                                Text(suggestedFilename)
                                    .font(.caption2.monospaced().weight(.bold))
                                    .foregroundStyle(BrillyPalette.goldAmber)
                                    .lineLimit(1)
                            }

                            ScrollView {
                                Text(renderedText.isEmpty ? "Building Coach Snapshot…" : renderedText)
                                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                                    .foregroundStyle(BrillyPalette.inkPrimary.opacity(0.92))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(height: 220)
                            .scrollBounceBehavior(.basedOnSize)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.black.opacity(0.32))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                                    )
                            )
                        }
                        .padding(14)
                        .brillySurface(store.surfaceStyle, cornerRadius: 18)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 20)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .navigationTitle("Export Coach Snapshot")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: options) {
                await rebuildSnapshotOffMainThread()
            }
            .fileExporter(
                isPresented: $showingFileExporter,
                document: StatsTextDocument(text: renderedText),
                contentType: options.format == .structuredJSON ? .json : .plainText,
                defaultFilename: suggestedFilename
            ) { result in
                switch result {
                case .success:
                    exportStatusNotice = "Saved \(suggestedFilename) cleanly."
                    store.triggerHaptic(.success)
                case .failure(let err):
                    exportStatusNotice = "Save cancelled: \(err.localizedDescription)"
                }
            }
            .onDisappear {
                copyResetTask?.cancel()
            }
        }
    }

    private func rebuildSnapshotOffMainThread() async {
        isGenerating = true
        let input = store.makeStatsExportInput()
        let currentOptions = options
        let output = await Task.detached(priority: .userInitiated) {
            StatsExportService.generate(input: input, options: currentOptions)
        }.value
        guard !Task.isCancelled else { return }
        renderedText = output
        isGenerating = false
    }

    private func copyToClipboard(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
        store.triggerHaptic(.success)
        withAnimation(.snappy(duration: 0.2)) {
            copiedFeedback = true
        }
        copyResetTask?.cancel()
        copyResetTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                copiedFeedback = false
            }
        }
    }
}

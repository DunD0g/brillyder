import Foundation

/// Runtime availability of Apple's private iCloud Sync (iCloud Drive + Key-Value Store).
/// Zero custom servers, zero Sign in with Apple UI — uses the user's iOS Apple Account automatically,
/// and degrades gracefully to local-only storage when sideloaded or signed out of iCloud.
public enum CloudSyncAvailability: Equatable, Sendable {
    case available
    case signedOutOrUnavailable
    case iCloudDriveDisabled

    public var isAvailable: Bool {
        self == .available
    }

    public var badgeText: String {
        switch self {
        case .available:
            return "Connected"
        case .signedOutOrUnavailable:
            return "Local Only"
        case .iCloudDriveDisabled:
            return "Drive Off"
        }
    }

    public var explanation: String {
        switch self {
        case .available:
            return "Automatically backed up to your private Apple iCloud Drive using your iPhone's Apple Account."
        case .signedOutOrUnavailable:
            return "Sign in to iCloud in iOS Settings to sync across devices. Sideloaded unsigned builds stay safely local-only."
        case .iCloudDriveDisabled:
            return "Turn on iCloud Drive for BrillyDer in iOS Settings → Apple Account → iCloud to enable automatic sync."
        }
    }
}

/// Lightweight preference & progress payload mirrored to `NSUbiquitousKeyValueStore` for near-instant sync
/// alongside the full iCloud Drive `VaultSnapshot` document.
public struct CloudKVPayload: Equatable, Sendable {
    public var lichessUsername: String
    public var chessComUsername: String
    public var experienceModeRaw: String?
    public var boardThemeRaw: String?
    public var calloutStyleRaw: String?
    public var dailyOpeningCourseIds: [String]
    public var solvedMistakeIds: [String]
    public var solvedEscapeIds: [String]
    public var dailyStreakDays: Int
    public var lastDailyCompletedDate: String?
    public var updatedAt: TimeInterval

    public init(
        lichessUsername: String = "",
        chessComUsername: String = "",
        experienceModeRaw: String? = nil,
        boardThemeRaw: String? = nil,
        calloutStyleRaw: String? = nil,
        dailyOpeningCourseIds: [String] = [],
        solvedMistakeIds: [String] = [],
        solvedEscapeIds: [String] = [],
        dailyStreakDays: Int = 0,
        lastDailyCompletedDate: String? = nil,
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.lichessUsername = lichessUsername
        self.chessComUsername = chessComUsername
        self.experienceModeRaw = experienceModeRaw
        self.boardThemeRaw = boardThemeRaw
        self.calloutStyleRaw = calloutStyleRaw
        self.dailyOpeningCourseIds = dailyOpeningCourseIds
        self.solvedMistakeIds = solvedMistakeIds
        self.solvedEscapeIds = solvedEscapeIds
        self.dailyStreakDays = dailyStreakDays
        self.lastDailyCompletedDate = lastDailyCompletedDate
        self.updatedAt = updatedAt
    }
}

public struct CloudPullResult: Sendable {
    public let availability: CloudSyncAvailability
    public let snapshot: VaultSnapshot?
    public let kv: CloudKVPayload?
    public let remoteModifiedAt: Date?

    public init(
        availability: CloudSyncAvailability,
        snapshot: VaultSnapshot?,
        kv: CloudKVPayload?,
        remoteModifiedAt: Date?
    ) {
        self.availability = availability
        self.snapshot = snapshot
        self.kv = kv
        self.remoteModifiedAt = remoteModifiedAt
    }
}

public struct CloudPushResult: Sendable {
    public let availability: CloudSyncAvailability
    public let syncedAt: Date?
    public let errorDescription: String?

    public init(availability: CloudSyncAvailability, syncedAt: Date?, errorDescription: String? = nil) {
        self.availability = availability
        self.syncedAt = syncedAt
        self.errorDescription = errorDescription
    }
}

/// Private Apple iCloud Sync service (iCloud Drive file vault + NSUbiquitousKeyValueStore).
/// All container discovery and coordinated file I/O execute off the main thread inside this actor.
public actor BrillyCloudSyncService {
    private static let vaultFilename = "brillyder_icloud_vault_v2.json"

    private enum KVSKey {
        static let lichess = "brilly_kv_lichess_v1"
        static let chessCom = "brilly_kv_chesscom_v1"
        static let experienceMode = "brilly_kv_experience_mode_v1"
        static let boardTheme = "brilly_kv_board_theme_v1"
        static let calloutStyle = "brilly_kv_callout_style_v1"
        static let dailyOpenings = "brilly_kv_daily_openings_v1"
        static let solvedMistakes = "brilly_kv_solved_mistakes_v1"
        static let solvedEscapes = "brilly_kv_solved_escapes_v1"
        static let dailyStreak = "brilly_kv_daily_streak_v1"
        static let lastDailyDate = "brilly_kv_last_daily_date_v1"
        static let updatedAt = "brilly_kv_updated_at_v1"
    }

    public init() {}

    /// Safely probes iCloud Drive availability without throwing or crashing when entitlements are absent.
    public func checkAvailability() -> CloudSyncAvailability {
        #if os(iOS) || os(macOS)
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return .signedOutOrUnavailable
        }
        guard FileManager.default.url(forUbiquityContainerIdentifier: nil) != nil else {
            return .iCloudDriveDisabled
        }
        return .available
        #else
        return .signedOutOrUnavailable
        #endif
    }

    /// Pulls the latest `VaultSnapshot` from iCloud Drive and lightweight fields from iCloud KVS.
    public func pull() -> CloudPullResult {
        let availability = checkAvailability()
        guard availability == .available else {
            return CloudPullResult(availability: availability, snapshot: nil, kv: nil, remoteModifiedAt: nil)
        }

        let kv = readKVPayload()
        guard let vaultURL = resolveCloudVaultURL(createDirectoryIfMissing: false) else {
            return CloudPullResult(availability: availability, snapshot: nil, kv: kv, remoteModifiedAt: nil)
        }

        let fm = FileManager.default
        // Trigger download if the file exists only as an evicted ubiquitous placeholder
        if !fm.fileExists(atPath: vaultURL.path) {
            try? fm.startDownloadingUbiquitousItem(at: vaultURL)
            return CloudPullResult(availability: availability, snapshot: nil, kv: kv, remoteModifiedAt: nil)
        }

        var readData: Data?
        var modDate: Date?
        var coordError: NSError?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(readingItemAt: vaultURL, options: [], error: &coordError) { url in
            readData = try? Data(contentsOf: url)
            modDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        }

        let snapshot: VaultSnapshot?
        if let data = readData {
            snapshot = try? JSONDecoder().decode(VaultSnapshot.self, from: data)
        } else {
            snapshot = nil
        }

        return CloudPullResult(
            availability: availability,
            snapshot: snapshot,
            kv: kv,
            remoteModifiedAt: modDate
        )
    }

    /// Writes the merged `VaultSnapshot` atomically to iCloud Drive and mirrors lightweight fields to KVS.
    public func push(snapshot: VaultSnapshot, kv: CloudKVPayload) -> CloudPushResult {
        let availability = checkAvailability()
        guard availability == .available else {
            return CloudPushResult(availability: availability, syncedAt: nil, errorDescription: nil)
        }

        writeKVPayload(kv)

        guard let vaultURL = resolveCloudVaultURL(createDirectoryIfMissing: true) else {
            return CloudPushResult(
                availability: .iCloudDriveDisabled,
                syncedAt: nil,
                errorDescription: "Could not locate private iCloud Drive container."
            )
        }

        let encodedData: Data
        do {
            encodedData = try JSONEncoder().encode(snapshot)
        } catch {
            return CloudPushResult(
                availability: availability,
                syncedAt: nil,
                errorDescription: "Could not encode vault for iCloud: \(error.localizedDescription)"
            )
        }

        var writeError: Error?
        var coordError: NSError?
        let coordinator = NSFileCoordinator(filePresenter: nil)
        coordinator.coordinate(writingItemAt: vaultURL, options: .forReplacing, error: &coordError) { url in
            do {
                #if os(iOS)
                try encodedData.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                #else
                try encodedData.write(to: url, options: [.atomic])
                #endif
            } catch {
                writeError = error
            }
        }

        if let err = coordError ?? writeError {
            return CloudPushResult(
                availability: availability,
                syncedAt: nil,
                errorDescription: err.localizedDescription
            )
        }

        return CloudPushResult(availability: availability, syncedAt: Date(), errorDescription: nil)
    }

    // MARK: - Private Helpers

    private func resolveCloudVaultURL(createDirectoryIfMissing: Bool) -> URL? {
        guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else {
            return nil
        }
        let docsDir = container.appendingPathComponent("Documents", isDirectory: true)
        if createDirectoryIfMissing {
            try? FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)
        }
        return docsDir.appendingPathComponent(Self.vaultFilename, isDirectory: false)
    }

    private func readKVPayload() -> CloudKVPayload? {
        let store = NSUbiquitousKeyValueStore.default
        store.synchronize()
        let updatedAt = store.double(forKey: KVSKey.updatedAt)
        let li = (store.string(forKey: KVSKey.lichess) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cc = (store.string(forKey: KVSKey.chessCom) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let solvedMistakes = store.array(forKey: KVSKey.solvedMistakes) as? [String] ?? []
        let solvedEscapes = store.array(forKey: KVSKey.solvedEscapes) as? [String] ?? []
        let dailyOpenings = store.array(forKey: KVSKey.dailyOpenings) as? [String] ?? []
        let streak = Int(store.longLong(forKey: KVSKey.dailyStreak))
        let lastDate = store.string(forKey: KVSKey.lastDailyDate)
        let expMode = store.string(forKey: KVSKey.experienceMode)
        let theme = store.string(forKey: KVSKey.boardTheme)
        let callout = store.string(forKey: KVSKey.calloutStyle)

        guard updatedAt > 0
            || !li.isEmpty
            || !cc.isEmpty
            || !solvedMistakes.isEmpty
            || !solvedEscapes.isEmpty
            || streak > 0 else {
            return nil
        }

        return CloudKVPayload(
            lichessUsername: li,
            chessComUsername: cc,
            experienceModeRaw: expMode,
            boardThemeRaw: theme,
            calloutStyleRaw: callout,
            dailyOpeningCourseIds: dailyOpenings,
            solvedMistakeIds: solvedMistakes,
            solvedEscapeIds: solvedEscapes,
            dailyStreakDays: streak,
            lastDailyCompletedDate: lastDate,
            updatedAt: updatedAt
        )
    }

    private func writeKVPayload(_ payload: CloudKVPayload) {
        let store = NSUbiquitousKeyValueStore.default
        store.set(payload.lichessUsername, forKey: KVSKey.lichess)
        store.set(payload.chessComUsername, forKey: KVSKey.chessCom)
        if let exp = payload.experienceModeRaw {
            store.set(exp, forKey: KVSKey.experienceMode)
        }
        if let theme = payload.boardThemeRaw {
            store.set(theme, forKey: KVSKey.boardTheme)
        }
        if let callout = payload.calloutStyleRaw {
            store.set(callout, forKey: KVSKey.calloutStyle)
        }
        store.set(Array(payload.dailyOpeningCourseIds.prefix(64)), forKey: KVSKey.dailyOpenings)
        // Cap KVS arrays safely well under Apple's 1 MB KVS budget (full sets also live in iCloud Drive vault JSON)
        store.set(Array(payload.solvedMistakeIds.suffix(1500)), forKey: KVSKey.solvedMistakes)
        store.set(Array(payload.solvedEscapeIds.prefix(500)), forKey: KVSKey.solvedEscapes)
        store.set(Int64(payload.dailyStreakDays), forKey: KVSKey.dailyStreak)
        if let d = payload.lastDailyCompletedDate {
            store.set(d, forKey: KVSKey.lastDailyDate)
        }
        store.set(payload.updatedAt, forKey: KVSKey.updatedAt)
        store.synchronize()
    }
}

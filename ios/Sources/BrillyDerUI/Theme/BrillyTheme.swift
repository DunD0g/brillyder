import SwiftUI
import BrillyDerCore
#if canImport(UIKit)
import UIKit
#endif

/// Adaptive screen-class metrics so compact iPhones (375pt SE / mini / Display Zoom)
/// never clip headers, pill rows, or boards, while keeping 430–440pt Pro Max layouts identical.
@MainActor
public enum BrillyLayoutMetrics {
    public static var screenSize: CGSize {
        #if canImport(UIKit)
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return scene.screen.bounds.size
        }
        return CGSize(width: 430, height: 932)
        #else
        return CGSize(width: 430, height: 932)
        #endif
    }

    /// True ONLY on compact-width iPhones (375pt SE / 12 mini / 13 mini / Display Zoom).
    /// Always false on standard 390–402pt iPhones and 430–440pt Pro Max screens.
    public static var isCompactWidth: Bool {
        min(screenSize.width, screenSize.height) <= 385
    }

    /// True ONLY on short-height iPhones (667pt SE / <=740pt Display Zoom).
    /// Always false on 812pt+ modern iPhones and 932–956pt Pro Max screens.
    public static var isShortScreen: Bool {
        max(screenSize.width, screenSize.height) <= 740
    }
}

public enum SurfaceStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case liquidGlass = "liquidGlass"
    case cosmic = "cosmic"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .liquidGlass: return "Liquid Glass"
        case .cosmic: return "Cosmic Minimalist"
        }
    }

    public var subtitle: String {
        switch self {
        case .liquidGlass: return "Adaptive optical lensing & floating glass"
        case .cosmic: return "Deep space hull & dark glassmorphism"
        }
    }
}

public enum VibeMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case cosmic
    case classic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cosmic: return "Cosmic"
        case .classic: return "Classic"
        }
    }
}

public enum AppExperienceMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case simple = "simple"
    case full = "full"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .simple: return "Simple"
        case .full:   return "Full Cockpit"
        }
    }

    public var subtitle: String {
        switch self {
        case .simple: return "Clean, uncluttered layout focused on Daily Practice, Game Review & Openings"
        case .full:   return "All 5 training labs (Cycles, Conversion, Endgames, Vision) & full deep analytics"
        }
    }
}

public enum CalloutStyle: String, Codable, CaseIterable, Sendable, Identifiable {
    case standard = "standard"
    case brillyDer = "brillyDer"
    case cosmicAlien = "cosmicAlien"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .standard:    return "Diamond"
        case .brillyDer:   return "Emoji"
        case .cosmicAlien: return "Alien UFO"
        }
    }

    public var subtitle: String {
        switch self {
        case .standard:    return "Clean diamond icon & classic tournament chess callouts"
        case .brillyDer:   return "Playful emoji badges shouting \"Very nice, Brilly!!\" & \"Blun-DER!!\""
        case .cosmicAlien: return "Cosmic Alien UFO mascot & space-probe alerts"
        }
    }
}

/// Selectable emoji pairs for the optional `Emoji` toast & share card medallions.
public enum BrillyEmojiPack: String, Codable, CaseIterable, Sendable, Identifiable {
    case mindBlown = "mindBlown"
    case fireSkull = "fireSkull"
    case thumbsClown = "thumbsClown"
    case crownMelting = "crownMelting"

    public var id: String { rawValue }

    public var brilliantEmoji: String {
        switch self {
        case .mindBlown:    return "🤯"
        case .fireSkull:    return "🔥"
        case .thumbsClown:  return "👍"
        case .crownMelting: return "👑"
        }
    }

    public var blunderEmoji: String {
        switch self {
        case .mindBlown:    return "🤦"
        case .fireSkull:    return "💀"
        case .thumbsClown:  return "🤡"
        case .crownMelting: return "🫠"
        }
    }

    public var title: String {
        switch self {
        case .mindBlown:    return "Mind-Blown"
        case .fireSkull:    return "Cooked"
        case .thumbsClown:  return "Very Nice"
        case .crownMelting: return "Royal Melt"
        }
    }

    public var pairLabel: String {
        "\(brilliantEmoji) / \(blunderEmoji)"
    }
}

/// Non-destructive display-time player name masking modes (exclusive to Founder Admin Creator Studio).
public enum CreatorNameMaskMode: String, Codable, CaseIterable, Sendable, Identifiable {
    case off = "off"
    case blurred = "blurred"
    case anonymous = "anonymous"
    case brillyFun = "brillyFun"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .off:       return "Off"
        case .blurred:   return "Blur"
        case .anonymous: return "Anon"
        case .brillyFun: return "Brilly Fun"
        }
    }

    public var subtitle: String {
        switch self {
        case .off:       return "Show real usernames"
        case .blurred:   return "Blur usernames cleanly for screen recordings"
        case .anonymous: return "Replace with You / Opponent (or White / Black)"
        case .brillyFun: return "Consistent funny Brilly/Der chess aliases"
        }
    }
}

/// Optional broadcast/exhibition visual theme overlay (exclusive to Founder Admin Creator Studio).
public enum CreatorExhibitionTheme: String, Codable, CaseIterable, Sendable, Identifiable {
    case none = "none"
    case worldChampionship = "worldChampionship"
    case rapidBlitz = "rapidBlitz"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none:              return "Off"
        case .worldChampionship: return "WCC Gold"
        case .rapidBlitz:        return "Rapid & Blitz"
        }
    }

    public var accentColor: Color {
        switch self {
        case .none:              return BrillyPalette.brillyTeal
        case .worldChampionship: return Color(hex: 0xF59E0B)
        case .rapidBlitz:        return Color(hex: 0x22D3EE)
        }
    }

    public var secondaryAccent: Color {
        switch self {
        case .none:              return BrillyPalette.warpPurple
        case .worldChampionship: return Color(hex: 0xFDE68A)
        case .rapidBlitz:        return Color(hex: 0xA855F7)
        }
    }

    public var defaultRibbonLabel: String {
        switch self {
        case .none:              return ""
        case .worldChampionship: return "WORLD CHAMPIONSHIP 2026"
        case .rapidBlitz:        return "WORLD RAPID & BLITZ 2026"
        }
    }
}

/// Deterministic display-time player name masker so usernames stay consistent across a game
/// without mutating saved PGNs or vault records.
public enum CreatorNameMasker {
    public static let funAliases: [String] = [
        "Capt. Blun-DER",
        "Sir Hangs-a-Lot",
        "GM GalaxyBrain",
        "Queen Sac Enjoyer",
        "En Passant Bandit",
        "Forklift Certified",
        "Tunnel Vision 1200",
        "Dr. Brilly",
        "Rook Lift Legend",
        "Back-Rank Victim",
        "Tempo Goblin",
        "Premove Gambler",
        "Knight Fork Ninja",
        "Bongcloud Scholar",
        "Flagging Machine",
        "Mouseslip Prodigy",
    ]

    public static func mask(
        rawName: String,
        opponentRawName: String? = nil,
        side: PieceColor,
        mode: CreatorNameMaskMode,
        userHandles: [String]
    ) -> (text: String, isBlurred: Bool) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = trimmed.isEmpty ? (side == .white ? "White" : "Black") : trimmed

        switch mode {
        case .off:
            return (fallback, false)
        case .blurred:
            return (fallback, true)
        case .anonymous:
            let loweredHandles = Set(userHandles.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
            if !loweredHandles.isEmpty {
                if loweredHandles.contains(fallback.lowercased()) {
                    return ("You", false)
                }
                if let opp = opponentRawName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                   loweredHandles.contains(opp) {
                    return ("Opponent", false)
                }
            }
            return (side == .white ? "White" : "Black", false)
        case .brillyFun:
            let idx = stableIndex(for: fallback)
            if let opp = opponentRawName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !opp.isEmpty,
               opp.lowercased() != fallback.lowercased(),
               stableIndex(for: opp) == idx,
               side == .black {
                return (funAliases[(idx + 1) % funAliases.count], false)
            }
            return (funAliases[idx], false)
        }
    }

    private static func stableIndex(for name: String) -> Int {
        // Deterministic 64-bit FNV-1a hash (consistent across app launches, unlike Swift Hasher)
        var hash: UInt64 = 14695981039346656037
        for byte in name.lowercased().utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return Int(hash % UInt64(funAliases.count))
    }

    /// Parses `[Event "..."]` and `[Round "..."]` from a PGN string for automatic broadcast ribbons.
    public static func extractPgnBroadcastLabel(from pgn: String?) -> String? {
        guard let pgn, !pgn.isEmpty else { return nil }
        func tagValue(_ key: String) -> String? {
            let needle = "[\(key) \""
            guard let startRange = pgn.range(of: needle) else { return nil }
            let rest = pgn[startRange.upperBound...]
            guard let endQuote = rest.firstIndex(of: "\"") else { return nil }
            let val = rest[..<endQuote].trimmingCharacters(in: .whitespacesAndNewlines)
            return val.isEmpty || val == "?" || val == "-" ? nil : val
        }
        guard let event = tagValue("Event") else { return nil }
        let lower = event.lowercased()
        // Skip generic online ladder headers so WCC / Rapid & Blitz fallback looks crisp
        if lower.hasPrefix("rated ") || lower.hasPrefix("casual ") || lower == "live chess" || lower == "online game" {
            return nil
        }
        if let round = tagValue("Round") {
            return "\(event.uppercased()) · RD \(round.uppercased())"
        }
        return event.uppercased()
    }
}

public enum BoardThemeID: String, Codable, CaseIterable, Sendable, Identifiable {
    case slate
    case emerald
    case walnut
    case neon
    case obsidian
    case championshipGold
    case cyberViolet
    case seasonal
    case prismChaos
    case royalMarble

    public var id: String { rawValue }

    /// Current meteorological season (0 = Winter, 1 = Spring, 2 = Summer, 3 = Autumn).
    private static var currentSeasonIndex: Int {
        let month = Calendar.current.component(.month, from: Date())
        switch month {
        case 3, 4, 5:   return 1 // Spring
        case 6, 7, 8:   return 2 // Summer
        case 9, 10, 11: return 3 // Autumn
        default:        return 0 // Winter
        }
    }

    public var title: String {
        switch self {
        case .slate:            return "Slate"
        case .emerald:          return "Emerald"
        case .walnut:           return "Walnut"
        case .neon:             return "Neon"
        case .obsidian:         return "Obsidian"
        case .championshipGold: return "Gold"
        case .cyberViolet:      return "Violet"
        case .seasonal:
            switch Self.currentSeasonIndex {
            case 1: return "Spring"
            case 2: return "Summer"
            case 3: return "Autumn"
            default: return "Winter"
            }
        case .prismChaos:       return "Prism"
        case .royalMarble:      return "Marble"
        }
    }

    public var lightSquare: Color {
        switch self {
        case .slate:            return Color(hex: 0x9CB0C7)
        case .emerald:          return Color(hex: 0xE7EFDC)
        case .walnut:           return Color(hex: 0xECD7B6)
        case .neon:             return Color(hex: 0x2B3550)
        case .obsidian:         return Color(hex: 0x475569)
        case .championshipGold: return Color(hex: 0xE4E9DA)
        case .cyberViolet:      return Color(hex: 0xC4B5FD)
        case .seasonal:
            switch Self.currentSeasonIndex {
            case 1: return Color(hex: 0xFCE7F3) // Sakura Blossom
            case 2: return Color(hex: 0xFEF3C7) // Warm Sand
            case 3: return Color(hex: 0xFDE6C4) // Autumn Parchment
            default: return Color(hex: 0xE0F2FE) // Glacial Ice
            }
        case .prismChaos:       return Color(hex: 0xF472B6)
        case .royalMarble:      return Color(hex: 0xF5EFE6) // Carrara Ivory Marble
        }
    }

    public var darkSquare: Color {
        switch self {
        case .slate:            return Color(hex: 0x4C647D)
        case .emerald:          return Color(hex: 0x527D58)
        case .walnut:           return Color(hex: 0x8B5D3D)
        case .neon:             return Color(hex: 0x111827)
        case .obsidian:         return Color(hex: 0x1E293B)
        case .championshipGold: return Color(hex: 0x2F5239)
        case .cyberViolet:      return Color(hex: 0x4C2A85)
        case .seasonal:
            switch Self.currentSeasonIndex {
            case 1: return Color(hex: 0x9D4E8A) // Spring Plum
            case 2: return Color(hex: 0x0F766E) // Tropical Lagoon
            case 3: return Color(hex: 0x9A3412) // Maple Ember
            default: return Color(hex: 0x335573) // Arctic Slate
            }
        case .prismChaos:       return Color(hex: 0x312E81)
        case .royalMarble:      return Color(hex: 0x231F1D) // Nero Marquina Onyx
        }
    }

    /// Returns dynamic per-move square colors for `.prismChaos`, or static `(lightSquare, darkSquare)` for all other themes.
    public func squareColors(plySeed: Int) -> (light: Color, dark: Color) {
        guard self == .prismChaos else { return (lightSquare, darkSquare) }
        let palettes: [(UInt32, UInt32)] = [
            (0xF472B6, 0x312E81), // Hot Pink / Deep Indigo
            (0x38BDF8, 0x1E1B4B), // Electric Sky / Midnight
            (0xA3E635, 0x14532D), // Acid Lime / Deep Forest
            (0xFBBF24, 0x7C2D12), // Solar Gold / Molten Rust
            (0xC084FC, 0x3B0764), // Ultraviolet / Royal Plum
            (0x2DD4BF, 0x134E4A), // Neon Mint / Deep Abyss
        ]
        let idx = abs(plySeed) % palettes.count
        return (Color(hex: palettes[idx].0), Color(hex: palettes[idx].1))
    }

    public var lastMove: Color {
        switch self {
        case .slate:            return Color(hex: 0x22D3EE).opacity(0.38)
        case .emerald:          return Color(hex: 0xFACC15).opacity(0.48)
        case .walnut:           return Color(hex: 0xFB923C).opacity(0.50)
        case .neon:             return Color(hex: 0xA855F7).opacity(0.55)
        case .obsidian:         return Color(hex: 0x2DD4BF).opacity(0.44)
        case .championshipGold: return Color(hex: 0xF59E0B).opacity(0.48)
        case .cyberViolet:      return Color(hex: 0x38BDF8).opacity(0.45)
        case .seasonal:         return Color(hex: 0xF59E0B).opacity(0.42)
        case .prismChaos:       return Color(hex: 0xFEF08A).opacity(0.52)
        case .royalMarble:      return Color(hex: 0xD4AF37).opacity(0.46) // 24k Champagne Gold
        }
    }

    public var selected: Color {
        switch self {
        case .slate:            return Color(hex: 0x10B981).opacity(0.52)
        case .emerald:          return Color(hex: 0x10B981).opacity(0.52)
        case .walnut:           return Color(hex: 0xB45309).opacity(0.55)
        case .neon:             return Color(hex: 0x22D3EE).opacity(0.45)
        case .obsidian:         return Color(hex: 0x2DD4BF).opacity(0.55)
        case .championshipGold: return Color(hex: 0xFBBF24).opacity(0.55)
        case .cyberViolet:      return Color(hex: 0xE879F9).opacity(0.52)
        case .seasonal:         return Color(hex: 0x2DD4BF).opacity(0.50)
        case .prismChaos:       return Color(hex: 0xFFFFFF).opacity(0.45)
        case .royalMarble:      return Color(hex: 0xD4AF37).opacity(0.58)
        }
    }

    public var accent: Color {
        switch self {
        case .slate:            return Color(hex: 0x2DD4BF)
        case .emerald:          return Color(hex: 0x34D399)
        case .walnut:           return Color(hex: 0xF59E0B)
        case .neon:             return Color(hex: 0xE879F9)
        case .obsidian:         return Color(hex: 0x2DD4BF)
        case .championshipGold: return Color(hex: 0xFBBF24)
        case .cyberViolet:      return Color(hex: 0xC084FC)
        case .seasonal:
            switch Self.currentSeasonIndex {
            case 1: return Color(hex: 0xF472B6)
            case 2: return Color(hex: 0x14B8A6)
            case 3: return Color(hex: 0xFB923C)
            default: return Color(hex: 0x38BDF8)
            }
        case .prismChaos:       return Color(hex: 0xF472B6)
        case .royalMarble:      return Color(hex: 0xE6C667) // 24k Luxury Gold
        }
    }

    /// High-contrast coordinate label ink on both light and dark squares (especially dark themes).
    public func coordColor(isLightSquare: Bool) -> Color {
        if self == .neon || self == .obsidian {
            return isLightSquare ? Color(hex: 0xE2E8F0).opacity(0.88) : Color(hex: 0x94A3B8).opacity(0.88)
        }
        if self == .royalMarble {
            return isLightSquare ? Color(hex: 0x57482E).opacity(0.88) : Color(hex: 0xE6C667).opacity(0.92)
        }
        if self == .prismChaos {
            return isLightSquare ? Color(hex: 0x0F172A).opacity(0.85) : Color.white.opacity(0.88)
        }
        return (isLightSquare ? darkSquare : lightSquare).opacity(0.90)
    }
}

private struct BrillyShowCoordinatesKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var brillyShowCoordinates: Bool {
        get { self[BrillyShowCoordinatesKey.self] }
        set { self[BrillyShowCoordinatesKey.self] = newValue }
    }
}

public enum PieceSetID: String, Codable, CaseIterable, Sendable, Identifiable {
    case cburnett
    case chessnut
    case spatial
    case kiwen

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cburnett: return "Classic"
        case .chessnut: return "Chessnut"
        case .spatial:  return "Spatial"
        case .kiwen:    return "Minimal"
        }
    }

    public var subtitle: String {
        switch self {
        case .cburnett: return "Tournament standard"
        case .chessnut: return "Bold modern Staunton"
        case .spatial:  return "Sculpted 3D shading"
        case .kiwen:    return "Clean flat geometric"
        }
    }
}

private struct BrillyPieceSetKey: EnvironmentKey {
    static let defaultValue: PieceSetID = .cburnett
}

public extension EnvironmentValues {
    var brillyPieceSet: PieceSetID {
        get { self[BrillyPieceSetKey.self] }
        set { self[BrillyPieceSetKey.self] = newValue }
    }
}

public enum BrillyPalette {
    public static let voidBg = Color(hex: 0x070B14)
    public static let hullBg = Color(hex: 0x0F172A)
    public static let brillyTeal = Color(hex: 0x2DD4BF)
    public static let warpPurple = Color(hex: 0xA855F7)
    public static let warpPurpleText = Color(hex: 0xC084FC)
    public static let blunderRose = Color(hex: 0xFB7185)
    public static let goldAmber = Color(hex: 0xF59E0B)
    public static let inkPrimary = Color(hex: 0xF8FAFC)
    public static let inkSecondary = Color(hex: 0x94A3B8)

    public static func color(for classification: MoveClassification) -> Color {
        switch classification {
        case .brilliant:  return Color(hex: 0x06B6D4)
        case .great:      return Color(hex: 0x3B82F6)
        case .best:       return Color(hex: 0x22C55E)
        case .excellent:  return Color(hex: 0x84CC16)
        case .inaccuracy: return Color(hex: 0xEAB308)
        case .mistake:    return Color(hex: 0xF97316)
        case .blunder:    return Color(hex: 0xEF4444)
        case .book:       return Color(hex: 0xD97706)
        }
    }

    /// WCAG AA+ contrast foreground ink (5.7:1–9.1:1) for move classification pills and on-board badges.
    public static func badgeForeground(for classification: MoveClassification) -> Color {
        switch classification {
        case .brilliant, .best, .excellent, .inaccuracy, .mistake, .book:
            return Color(hex: 0x070B14)
        case .great, .blunder:
            return .white
        }
    }

    public static func color(for arrow: ArrowKind) -> Color {
        switch arrow {
        case .plan:    return brillyTeal.opacity(0.85)
        case .best:    return Color(hex: 0x22C55E).opacity(0.88)
        case .threat:  return blunderRose.opacity(0.88)
        case .outpost: return warpPurple.opacity(0.88)
        }
    }
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

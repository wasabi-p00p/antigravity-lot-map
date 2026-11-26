import SwiftUI
import AppKit

/// Exact color palette matching lot-map's `palette.ts`, plus curated art-directed presets and custom overrides.
public struct LotPalette: Equatable, Sendable {
    public var ground: String
    public var raised: String
    public var line: String
    public var spoke: String
    public var bone: String
    public var ash: String
    public var dim: String
    public var accent: String
    public var hot: String
    public var red: String
    public var mem: String
    public var memHot: String
    public var trail: String
    /// Feed color for running rows (`●` blue — distinct from warm gold/red on both dark and light themes).
    public var runningBlue: String

    public init(
        ground: String,
        raised: String,
        line: String,
        spoke: String,
        bone: String,
        ash: String,
        dim: String,
        accent: String,
        hot: String,
        red: String,
        mem: String,
        memHot: String,
        trail: String,
        runningBlue: String
    ) {
        self.ground = ground
        self.raised = raised
        self.line = line
        self.spoke = spoke
        self.bone = bone
        self.ash = ash
        self.dim = dim
        self.accent = accent
        self.hot = hot
        self.red = red
        self.mem = mem
        self.memHot = memHot
        self.trail = trail
        self.runningBlue = runningBlue
    }

    // Exact lot-map DARK palette (`hooks/palette.ts`)
    public static let dark = LotPalette(
        ground: "#0a0c11",
        raised: "#12151c",
        line: "#272c36",
        spoke: "#1a1e27",
        bone: "#ebe6dc",
        ash: "#9ba1ab",
        dim: "#6b7280",
        accent: "#e1ac6e",
        hot: "#f0c595",
        red: "#e8654f",
        mem: "#62c7ba",
        memHot: "#a5e6dc",
        trail: "#ebe6dd",
        runningBlue: "#609ef7"
    )

    // Exact lot-map LIGHT palette (`hooks/palette.ts`)
    public static let light = LotPalette(
        ground: "#f5f2ea",
        raised: "#ffffff",
        line: "#cfc9bc",
        spoke: "#e3ded2",
        bone: "#1f2228",
        ash: "#5f6570",
        dim: "#8b909a",
        accent: "#b8762a",
        hot: "#8f560f",
        red: "#c5402b",
        mem: "#1c8c81",
        memHot: "#136a62",
        trail: "#9c978b",
        runningBlue: "#2563eb"
    )

    // Cobalt Slate preset (inspired by lot-map `docs/map-colors.png` left)
    public static let cobalt = LotPalette(
        ground: "#242b38",
        raised: "#2c3444",
        line: "#414c61",
        spoke: "#333c4e",
        bone: "#e6edf7",
        ash: "#9aa8be",
        dim: "#6c7a91",
        accent: "#7fb4ff",
        hot: "#b8d6ff",
        red: "#e8654f",
        mem: "#62c7ba",
        memHot: "#a5e6dc",
        trail: "#cfd9e8",
        runningBlue: "#7fb4ff"
    )

    // Phosphor Emerald preset (inspired by lot-map `docs/map-colors.png` right)
    public static let phosphor = LotPalette(
        ground: "#051008",
        raised: "#0a1b0e",
        line: "#183b22",
        spoke: "#102817",
        bone: "#d8f7e0",
        ash: "#7ab58a",
        dim: "#477855",
        accent: "#3de077",
        hot: "#85f7ab",
        red: "#e8654f",
        mem: "#5ce6c8",
        memHot: "#a8faea",
        trail: "#c8ebd2",
        runningBlue: "#59c3ff"
    )

    // Antigravity Obsidian-Indigo accent preset
    public static let antigravity = LotPalette(
        ground: "#090b12",
        raised: "#111524",
        line: "#242b42",
        spoke: "#171c2e",
        bone: "#edf0f7",
        ash: "#949eb8",
        dim: "#636d87",
        accent: "#7aa2f7",
        hot: "#b4cbff",
        red: "#f0685c",
        mem: "#5fd1c2",
        memHot: "#a5f0e5",
        trail: "#dde3f2",
        runningBlue: "#7aa2f7"
    )

    public static let colorKeyNames: [String: WritableKeyPath<LotPalette, String>] = [
        "background": \.ground,
        "node": \.raised,
        "line": \.line,
        "spoke": \.spoke,
        "text": \.bone,
        "label": \.ash,
        "faint": \.dim,
        "accent": \.accent,
        "active": \.hot,
        "error": \.red,
        "memory": \.mem,
        "memoryActive": \.memHot,
        "route": \.trail,
    ]

    /// Applies comma-separated `name=#rrggbb` overrides matching lot-map's `colors` option.
    public func applyingOverrides(_ raw: String) -> LotPalette {
        var copy = self
        let pairs = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        for pair in pairs {
            guard let eq = pair.firstIndex(of: "=") else { continue }
            let key = String(pair[..<eq]).trimmingCharacters(in: .whitespaces)
            let val = String(pair[pair.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            guard let kp = Self.colorKeyNames[key], let normalized = Self.normalizeHex(val) else { continue }
            copy[keyPath: kp] = normalized
        }
        return copy
    }

    public static func normalizeHex(_ raw: String) -> String? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard s.hasPrefix("#") else { return nil }
        let digits = String(s.dropFirst())
        let hexChars = CharacterSet(charactersIn: "0123456789abcdef")
        guard digits.unicodeScalars.allSatisfy({ hexChars.contains($0) }) else { return nil }
        if digits.count == 3 {
            let expanded = digits.map { "\($0)\($0)" }.joined()
            return "#\(expanded)"
        }
        if digits.count == 6 {
            return "#\(digits)"
        }
        return nil
    }
}

public enum PalettePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case classic
    case cobalt
    case phosphor
    case antigravity

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classic: return "Classic"
        case .cobalt: return "Cobalt Slate"
        case .phosphor: return "Phosphor"
        case .antigravity: return "Antigravity"
        }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

public extension NSColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = CGFloat((rgb >> 16) & 0xFF) / 255.0
        let g = CGFloat((rgb >> 8) & 0xFF) / 255.0
        let b = CGFloat(rgb & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}

public extension LotPalette {
    var groundColor: Color { Color(hex: ground) }
    var raisedColor: Color { Color(hex: raised) }
    var lineColor: Color { Color(hex: line) }
    var spokeColor: Color { Color(hex: spoke) }
    var boneColor: Color { Color(hex: bone) }
    var ashColor: Color { Color(hex: ash) }
    var dimColor: Color { Color(hex: dim) }
    var accentColor: Color { Color(hex: accent) }
    var hotColor: Color { Color(hex: hot) }
    var redColor: Color { Color(hex: red) }
    var memColor: Color { Color(hex: mem) }
    var memHotColor: Color { Color(hex: memHot) }
    var trailColor: Color { Color(hex: trail) }
    var runningBlueColor: Color { Color(hex: runningBlue) }
}

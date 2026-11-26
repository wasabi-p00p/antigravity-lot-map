import Foundation
import SwiftUI

public enum MapTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case auto
    case dark
    case light

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .auto: return "Auto"
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }
}

public enum MapLayout: String, CaseIterable, Codable, Identifiable, Sendable {
    case youTop = "you-top"
    case youBottom = "you-bottom"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .youTop: return "You at top"
        case .youBottom: return "You at bottom"
        }
    }
}

public enum MapMotion: String, CaseIterable, Codable, Identifiable, Sendable {
    case full
    case reduced

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .full: return "Full"
        case .reduced: return "Reduced"
        }
    }
}

public enum FeedTextSize: String, CaseIterable, Codable, Identifiable, Sendable {
    case caption
    case footnote
    case body

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .caption: return "Caption"
        case .footnote: return "Footnote"
        case .body: return "Body"
        }
    }

    public var pointSize: CGFloat {
        switch self {
        case .caption: return 10.5
        case .footnote: return 11.5
        case .body: return 13.0
        }
    }

    public var nowPointSize: CGFloat {
        switch self {
        case .caption: return 11.5
        case .footnote: return 12.5
        case .body: return 14.0
        }
    }
}

public enum ContextWindowMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case model
    case compaction

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .model: return "Model (1M)"
        case .compaction: return "Compaction (200k)"
        }
    }
}

public enum LogRowsMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case fixed16 = "16"
    case fill = "fill"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .fixed16: return "16 rows"
        case .fill: return "Fill pane"
        }
    }
}

/// Complete persisted user configuration mirroring lot-map's `Setup`.
public struct MapSetup: Codable, Equatable, Sendable {
    public var language: MapLanguage = .en
    public var coreName: String = "AGY"
    public var theme: MapTheme = .dark
    public var preset: PalettePreset = .classic
    public var customColors: String = ""
    public var layout: MapLayout = .youTop
    public var motion: MapMotion = .full
    public var textSize: FeedTextSize = .footnote
    public var logRows: LogRowsMode = .fill
    public var contextCost: Bool = true
    public var contextWindow: ContextWindowMode = .compaction
    public var subagentNames: Bool = true
    public var hookReasons: Bool = false
    public var memoryServers: String = "memory"
    public var memoryPaths: String = ".gemini/memory,knowledge,MEMORY.md"
    public var alwaysOnTop: Bool = false
    public var autoFollowActive: Bool = true

    public init() {}

    public var strings: LotStrings {
        LotStrings.forLanguage(language)
    }

    public var sanitizedCore: String {
        let trimmed = coreName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "AGY" }
        return String(trimmed.prefix(10))
    }

    public var memoryServerSet: Set<String> {
        Set(memoryServers.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty })
    }

    public var memoryPathList: [String] {
        memoryPaths.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    public func resolvedPalette(systemIsDark: Bool) -> LotPalette {
        let base: LotPalette
        switch preset {
        case .classic:
            switch theme {
            case .dark: base = .dark
            case .light: base = .light
            case .auto: base = systemIsDark ? .dark : .light
            }
        case .cobalt:
            base = (theme == .light) ? .light : .cobalt
        case .phosphor:
            base = (theme == .light) ? .light : .phosphor
        case .antigravity:
            base = (theme == .light) ? .light : .antigravity
        }
        return customColors.trimmingCharacters(in: .whitespaces).isEmpty ? base : base.applyingOverrides(customColors)
    }

    private static let storageKey = "com.antigravity.lotmap.setup.v1"

    public static func load() -> MapSetup {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(MapSetup.self, from: data) else {
            return MapSetup()
        }
        return decoded
    }

    public func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

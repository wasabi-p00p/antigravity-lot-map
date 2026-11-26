import Foundation

/// The ten fixed stations around the Lot Map ring, in clockwise order starting from top (`you-top`).
public enum StationId: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case you
    case model
    case memory
    case files
    case shell
    case web
    case browser
    case agents
    case skills
    case hooks

    public var id: String { rawValue }

    /// Index 0..9 in ring order.
    public var ringIndex: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }
}

public enum EntryOrigin: String, Codable, Hashable, Sendable {
    case core
    case inbound
    case agents
}

public enum EntryStatus: String, Codable, Hashable, Sendable {
    case run
    case ok
    case err
    case block

    public var isFault: Bool {
        self == .err || self == .block
    }
}

public enum EntryMark: String, Codable, Hashable, Sendable {
    case `switch`
    case done
}

/// A single classified activity event on the board (privacy-safe: names/labels only, never content).
public struct BoardEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let station: StationId
    public var label: String
    public let from: EntryOrigin
    public let startedAt: TimeInterval
    public var endedAt: TimeInterval?
    public var status: EntryStatus
    public var agentId: String?
    public var agentName: String?
    public var mark: EntryMark?
    public var taskId: String?
    public var tokens: Int?
    public var shared: Bool

    public init(
        id: String = UUID().uuidString,
        station: StationId,
        label: String,
        from: EntryOrigin = .core,
        startedAt: TimeInterval,
        endedAt: TimeInterval? = nil,
        status: EntryStatus = .run,
        agentId: String? = nil,
        agentName: String? = nil,
        mark: EntryMark? = nil,
        taskId: String? = nil,
        tokens: Int? = nil,
        shared: Bool = false
    ) {
        self.id = id
        self.station = station
        self.label = label
        self.from = from
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.status = status
        self.agentId = agentId
        self.agentName = agentName
        self.mark = mark
        self.taskId = taskId
        self.tokens = tokens
        self.shared = shared
    }

    public var isPlain: Bool {
        status == .ok && mark == nil
    }
}

/// A folded row in the activity feed below the map.
public struct FeedRow: Identifiable, Hashable, Sendable {
    public var id: String { entry.id }
    public var entry: BoardEntry
    public var times: Int
    public var tookMs: Int
    public var tokens: Int?
    public var isShared: Bool
    public var isHeld: Bool

    public init(
        entry: BoardEntry,
        times: Int = 1,
        tookMs: Int = 0,
        tokens: Int? = nil,
        isShared: Bool = false,
        isHeld: Bool = false
    ) {
        self.entry = entry
        self.times = times
        self.tookMs = tookMs
        self.tokens = tokens
        self.isShared = isShared
        self.isHeld = isHeld
    }
}

/// Complete live state of one session's board.
public struct BoardState: Codable, Sendable {
    public var entries: [BoardEntry] = []
    public var counts: [StationId: Int] = [:]
    public var faults: [StationId: Int] = [:]
    public var spent: [StationId: Int] = [:]
    /// Unasked memory items pushed by hooks (shown as `↓N` under Memory).
    public var pushed: Int = 0
    /// Active subagent conversation/task IDs orbiting the Agents station.
    public var agents: [String] = []
    /// Display names for known subagents (when `subagentNames` is enabled).
    public var agentNames: [String: String] = [:]
    /// Current model identifier.
    public var model: String?
    /// Current model step counter in the session.
    public var step: Int = 0
    /// Context window fill percentage (0...100).
    public var contextPercent: Double?
    /// Last raw input+cache token count.
    public var contextTokens: Int?
    /// Timestamp when the model last switched (triggers core + Model resonance rings).
    public var switchedAt: TimeInterval?
    /// Currently expanded row ID in the activity feed.
    public var openRowId: String?

    public init() {}
}

/// A discovered Antigravity conversation session on disk.
public struct SessionInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let transcriptPath: URL
    public let brainDir: URL
    public let sourceApp: String
    public var lastModified: Date
    public var isActive: Bool
    public var model: String?
    public var stepCount: Int

    public var shortId: String {
        String(id.prefix(8))
    }
}

/// Raw telemetry event ingested from either Antigravity hooks or live transcript tailing.
public struct HookEventPayload: Codable, Sendable {
    public let event: String
    public let timestamp: TimeInterval
    public let conversationId: String?
    public let modelName: String?
    public let toolName: String?
    public let toolId: String?
    public let toolArgs: [String: String]?
    public let error: String?
    public let terminationReason: String?
    public let stepIdx: Int?
    public let invocationNum: Int?
    public let cwd: String?
    public let hookReason: String?
    public let memoryRecords: [String]?
}

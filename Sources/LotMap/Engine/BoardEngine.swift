import Foundation

public struct RouteStop: Equatable, Sendable {
    public let station: StationId
    public var at: TimeInterval
}

public struct NowSummary: Equatable, Sendable {
    public let what: String
    public let meter: String
    public let isRunning: Bool
}

/// Pure, deterministic state machine replicating `lot-map/hooks/board.ts`, `feed.ts`, `cost.ts`, and `draw.ts` queries.
public enum BoardEngine {
    public static let keepLimit = 80
    public static let heldLimit = 40
    public static let shownLimit = 40
    public static let crewLimit = 12
    public static let listRowsDefault = 16
    public static let sharedAtMost = 3
    public static let trailStopsMax = 7

    // Exact animation timings from `hooks/draw.ts` (in seconds)
    public static let pulseDur: TimeInterval = 0.800
    public static let rippleDur: TimeInterval = 0.450
    public static let glowDur: TimeInterval = 3.200
    public static let alarmDur: TimeInterval = 6.000
    public static let switchDur: TimeInterval = 8.000
    public static let doneDur: TimeInterval = 1.100
    public static let trailHoldDur: TimeInterval = 40.0
    public static let trailFadeDur: TimeInterval = 20.0

    public static func kept(_ entries: [BoardEntry]) -> [BoardEntry] {
        let from = entries.count - keepLimit
        if from <= 0 { return entries }
        var room = heldLimit
        var heldIds = Set<String>()
        for i in stride(from: from - 1, through: 0, by: -1) where room > 0 {
            let e = entries[i]
            if e.status == .run && e.taskId != nil {
                heldIds.insert(e.id)
                room -= 1
            }
        }
        return entries.enumerated().compactMap { idx, e in
            (idx >= from || heldIds.contains(e.id)) ? e : nil
        }
    }

    public static func shownOf(_ entries: [BoardEntry]) -> [BoardEntry] {
        let from = entries.count - shownLimit
        if from <= 0 { return entries }
        return entries.enumerated().compactMap { idx, e in
            (idx >= from || e.status == .run) ? e : nil
        }
    }

    /// Consecutive main-loop stations visited (omitting `model` and subagent calls), matching `routeOf` in `draw.ts`.
    public static func routeOf(_ entries: [BoardEntry], maxStops: Int = trailStopsMax) -> [RouteStop] {
        var stops: [RouteStop] = []
        for e in entries {
            if e.from == .agents || e.station == .model { continue }
            if let last = stops.last, last.station == e.station {
                stops[stops.count - 1].at = e.startedAt
            } else {
                stops.append(RouteStop(station: e.station, at: e.startedAt))
            }
        }
        return Array(stops.suffix(maxStops))
    }

    /// Begins an activity entry on the board and updates station counts, faults, pushed memory, and orbiting crew.
    @discardableResult
    public static func begin(
        on board: inout BoardState,
        id: String = UUID().uuidString,
        station: StationId,
        label: String,
        from: EntryOrigin = .core,
        status: EntryStatus = .run,
        startedAt: TimeInterval,
        endedAt: TimeInterval? = nil,
        agentId: String? = nil,
        agentName: String? = nil,
        mark: EntryMark? = nil,
        taskId: String? = nil,
        uncounted: Bool = false
    ) -> String {
        let cleaned = ActionClassifier.clean(label)
        let entry = BoardEntry(
            id: id,
            station: station,
            label: cleaned,
            from: from,
            startedAt: startedAt,
            endedAt: status == .run ? nil : (endedAt ?? startedAt),
            status: status,
            agentId: agentId,
            agentName: agentName,
            mark: mark,
            taskId: taskId
        )

        board.entries = kept(board.entries + [entry])
        if !uncounted {
            board.counts[station, default: 0] += 1
            if station == .memory && from == .inbound {
                board.pushed += 1
            }
        }
        if status.isFault && station != .you {
            board.faults[station, default: 0] += 1
        }
        if let aid = agentId, !aid.isEmpty {
            if !board.agents.contains(aid) {
                board.agents.append(aid)
                if board.agents.count > crewLimit {
                    board.agents.removeFirst(board.agents.count - crewLimit)
                }
            }
            if let aname = agentName, !aname.isEmpty {
                board.agentNames[aid] = ActionClassifier.cut(aname, max: 40)
            }
        }
        return id
    }

    public static func finish(
        on board: inout BoardState,
        id: String,
        status: EntryStatus,
        endedAt: TimeInterval
    ) {
        guard let idx = board.entries.lastIndex(where: { $0.id == id && $0.status == .run }) else { return }
        board.entries[idx].status = status
        board.entries[idx].endedAt = max(board.entries[idx].startedAt, endedAt)
        if status.isFault && board.entries[idx].station != .you {
            board.faults[board.entries[idx].station, default: 0] += 1
        }
    }

    public static func retireAgent(on board: inout BoardState, agentId: String) {
        board.agents.removeAll { $0 == agentId }
    }

    /// Charges token growth across the calls answered by the next model step (`cost.ts`).
    public static func chargeContextGrowth(
        on board: inout BoardState,
        callIds: [String],
        before: Int?,
        after: Int?
    ) {
        guard let before, let after, !callIds.isEmpty, after > before else { return }
        let grown = after - before
        let idSet = Set(callIds)
        let matchingIndices = board.entries.indices.filter { idSet.contains(board.entries[$0].id) }
        guard !matchingIndices.isEmpty else { return }

        if matchingIndices.count <= sharedAtMost {
            let share = Double(grown) / Double(matchingIndices.count)
            let rounded = Int(share.rounded())
            let isShared = matchingIndices.count > 1
            for idx in matchingIndices {
                board.entries[idx].tokens = rounded
                board.entries[idx].shared = isShared
                board.spent[board.entries[idx].station, default: 0] += rounded
            }
        } else {
            let stations = Set(matchingIndices.map { board.entries[$0].station })
            if stations.count == 1, let only = stations.first {
                board.spent[only, default: 0] += grown
            }
        }
    }

    /// Folds consecutive finished entries at the same station, keeping running calls anchored at the bottom (`feed.ts`).
    public static func foldRows(
        _ entries: [BoardEntry],
        maxRows: Int = listRowsDefault,
        apartBySubagent: Bool = false,
        stationFilter: StationId? = nil
    ) -> [FeedRow] {
        let filtered = stationFilter == nil ? entries : entries.filter { $0.station == stationFilter }
        var rows: [FeedRow] = []
        var running: [FeedRow] = []
        var isCut = false
        let heldMax = max(1, maxRows / 2)

        for e in filtered.reversed() {
            let tookMs = e.endedAt.map { max(0, Int((($0 - e.startedAt) * 1000.0).rounded())) } ?? 0
            if !isCut,
               var last = rows.last,
               e.isPlain,
               last.entry.isPlain,
               last.entry.station == e.station,
               last.entry.from == e.from,
               (!apartBySubagent || last.entry.agentId == e.agentId) {
                last.times += 1
                last.tookMs += tookMs
                if e.tokens != nil || last.tokens != nil {
                    if e.tokens == nil || last.tokens == nil || e.shared {
                        last.isShared = true
                    }
                    last.tokens = (last.tokens ?? 0) + (e.tokens ?? 0)
                }
                rows[rows.count - 1] = last
                continue
            }

            if rows.count >= maxRows {
                isCut = true
                if e.status != .run { continue }
                if running.count < heldMax {
                    running.append(FeedRow(
                        entry: e,
                        times: 1,
                        tookMs: tookMs,
                        tokens: e.tokens,
                        isShared: e.shared,
                        isHeld: true
                    ))
                } else if !running.isEmpty {
                    running[running.count - 1].times += 1
                }
                continue
            }

            rows.append(FeedRow(
                entry: e,
                times: 1,
                tookMs: tookMs,
                tokens: e.tokens,
                isShared: e.shared,
                isHeld: false
            ))
        }

        if running.isEmpty {
            return rows
        }
        let headCount = max(0, maxRows - running.count)
        return Array(rows.prefix(headCount)) + running
    }

    /// Computes whole-turn durations mapped to `answer ready` (`mark == .done`) entry IDs.
    public static func turnDurationsMs(for entries: [BoardEntry]) -> [String: Int] {
        var result: [String: Int] = [:]
        var askedAt: TimeInterval?
        for e in entries {
            if e.station == .you && e.from == .inbound && e.mark == nil {
                askedAt = e.startedAt
            }
            if e.mark == .done, let start = askedAt {
                result[e.id] = max(0, Int(((e.startedAt - start) * 1000.0).rounded()))
                askedAt = nil
            }
        }
        return result
    }

    /// Computes the "Line of Now" summary text and optional meter (`nowParts` in `feed.ts`).
    public static func nowSummary(board: BoardState, strings: LotStrings) -> NowSummary {
        let running = board.entries.filter { $0.status == .run }
        let top = running.last
        let what: String
        if let top {
            let more = running.count > 1 ? strings.andMore(running.count - 1) : ""
            what = "\(strings.stationName(top.station)): \(top.label)\(more)"
        } else {
            what = strings.idle
        }
        var parts: [String] = []
        if let pct = board.contextPercent {
            parts.append("\(Int(pct.rounded()))%")
        }
        if let model = board.model, top?.station != .model {
            parts.append(ActionClassifier.shortModel(model))
        }
        return NowSummary(what: what, meter: parts.joined(separator: " · "), isRunning: !running.isEmpty)
    }
}

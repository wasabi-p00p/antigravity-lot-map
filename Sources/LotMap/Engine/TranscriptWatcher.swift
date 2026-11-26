import Foundation

/// Watches Antigravity's local `transcript.jsonl` files across App (`~/.gemini/antigravity/brain`),
/// CLI (`~/.gemini/antigravity-cli/brain`), and IDE (`~/.gemini/antigravity-ide/brain`) in real time.
///
/// Zero external network calls. Reads only appended JSONL lines and extracts privacy-safe metadata:
/// tool names, last two path segments, hostnames, token counts, model names, and subagent links.
@MainActor
public final class TranscriptWatcher {
    public var onSessionsUpdated: (([SessionInfo]) -> Void)?
    public var onBoardUpdated: ((String, BoardState) -> Void)?

    private let fm = FileManager.default
    private var scanTimer: Timer?
    private var tailTimer: Timer?

    /// Known sessions indexed by conversationId.
    private var sessionsById: [String: SessionInfo] = [:]
    /// Live board states indexed by root conversationId.
    private var boardsBySession: [String: BoardState] = [:]
    /// Incremental byte offsets per transcript file URL.
    private var fileOffsets: [URL: UInt64] = [:]
    /// Partial line buffers for incomplete JSONL lines being written.
    private var partialBuffers: [URL: Data] = [:]
    /// Child subagent conversationId -> (parentSessionId, roleName)
    private var subagentParents: [String: (parentId: String, role: String)] = [:]
    /// Pending tool calls per conversation (FIFO queue of entryIds started by PLANNER_RESPONSE, closed by GENERIC results).
    private var pendingToolQueue: [String: [(entryId: String, toolName: String, isSubagentSpawn: Bool, role: String)]] = [:]
    /// Pending main-loop call IDs awaiting next step's token delta for `contextCost`.
    private var pendingCostCalls: [String: [String]] = [:]
    /// Last token reading per session for delta calculation.
    private var lastContextTokens: [String: Int] = [:]
    /// Currently selected session ID (nil = auto-follow most recently updated root session).
    public var watchedSessionId: String?
    public var setup: MapSetup = MapSetup()

    private let isoFormatterWithFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private let isoFormatterBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    public init() {}

    public func start() {
        stop()
        scanForSessions()
        pollActiveTranscripts()

        scanTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scanForSessions()
            }
        }
        tailTimer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pollActiveTranscripts()
            }
        }
    }

    public func stop() {
        scanTimer?.invalidate()
        scanTimer = nil
        tailTimer?.invalidate()
        tailTimer = nil
    }

    public func board(for sessionId: String) -> BoardState {
        boardsBySession[sessionId] ?? BoardState()
    }

    public func resetSession(_ sessionId: String) {
        if let info = sessionsById[sessionId] {
            fileOffsets[info.transcriptPath] = nil
            partialBuffers[info.transcriptPath] = nil
        }
        boardsBySession[sessionId] = BoardState()
        pendingToolQueue[sessionId] = []
        pendingCostCalls[sessionId] = []
        lastContextTokens[sessionId] = nil
        pollActiveTranscripts()
    }

    /// Applies a real-time hook event (from `HookListener`) onto the matching conversation board.
    public func ingestHookEvent(_ payload: HookEventPayload) {
        let targetId = payload.conversationId ?? mostRecentRootSessionId()
        guard let rawSessionId = targetId else { return }
        let (rootId, origin, agentId, agentName) = resolveOwner(for: rawSessionId)
        var board = boardsBySession[rootId] ?? BoardState()
        let ts = payload.timestamp > 0 ? payload.timestamp : Date().timeIntervalSince1970
        let t = setup.strings

        switch payload.event {
        case "SessionStart":
            if let model = payload.modelName, !model.isEmpty, model != "auto" {
                board.model = model
            }
            BoardEngine.begin(
                on: &board,
                station: .hooks,
                label: t.addedContext(t.atStart),
                from: .inbound,
                status: .ok,
                startedAt: ts,
                endedAt: ts
            )

        case "PreInvocation":
            if let model = payload.modelName, !model.isEmpty, model != "auto" {
                handleModelSwitchIfNeeded(newModel: model, on: &board, at: ts)
            }
            let stepNum = payload.invocationNum ?? (board.step + 1)
            board.step = max(board.step, stepNum)
            let modelLabel = board.model.map { ActionClassifier.shortModel($0) } ?? "model"
            let suffix = origin == .agents ? " · \(agentName ?? t.subagent)" : ""
            let label = "\(modelLabel) · \(t.step(stepNum))\(suffix)"
            // Close any lingering running model step for this agent
            closeRunningModelSteps(on: &board, agentId: agentId, at: ts)
            BoardEngine.begin(
                on: &board,
                id: "hook-model-\(rawSessionId)-\(stepNum)",
                station: .model,
                label: label,
                from: origin,
                status: .run,
                startedAt: ts,
                agentId: agentId,
                agentName: agentName
            )

        case "PostToolUse":
            let toolName = payload.toolName ?? "tool"
            let hasError = !(payload.error ?? "").isEmpty
            // Close matching pending tool if one is open, else record instant completed entry
            if let openIdx = board.entries.lastIndex(where: { $0.status == .run && $0.agentId == agentId && $0.station != .model }) {
                BoardEngine.finish(on: &board, id: board.entries[openIdx].id, status: hasError ? .err : .ok, endedAt: ts)
            } else {
                let classified = ActionClassifier.classifyTool(
                    name: toolName,
                    args: payload.toolArgs ?? [:],
                    setup: setup,
                    from: origin
                )
                BoardEngine.begin(
                    on: &board,
                    station: classified.station,
                    label: classified.label,
                    from: origin,
                    status: hasError ? .err : .ok,
                    startedAt: ts - 0.15,
                    endedAt: ts,
                    agentId: agentId,
                    agentName: agentName
                )
            }
            if let records = payload.memoryRecords, !records.isEmpty {
                let shown = records.prefix(4).map { "#\($0)" }.joined(separator: " ")
                BoardEngine.begin(
                    on: &board,
                    station: .memory,
                    label: t.records(records.count, shown: shown),
                    from: .inbound,
                    status: .ok,
                    startedAt: ts,
                    endedAt: ts
                )
            }

        case "PostInvocation":
            closeRunningModelSteps(on: &board, agentId: agentId, at: ts)

        case "Stop":
            closeRunningModelSteps(on: &board, agentId: agentId, at: ts)
            if origin == .agents, let aid = agentId {
                BoardEngine.retireAgent(on: &board, agentId: aid)
            } else {
                let aborted = payload.terminationReason == "USER_CANCELED" || payload.terminationReason == "ERROR"
                BoardEngine.begin(
                    on: &board,
                    station: .you,
                    label: aborted ? t.turnAborted : t.answerReady,
                    from: .core,
                    status: aborted ? .err : .ok,
                    startedAt: ts,
                    endedAt: ts,
                    mark: aborted ? nil : .done
                )
                pendingCostCalls[rootId] = []
            }

        default:
            break
        }

        boardsBySession[rootId] = board
        onBoardUpdated?(rootId, board)
    }

    // MARK: - Discovery

    private var brainRoots: [(url: URL, label: String)] {
        let home = fm.homeDirectoryForCurrentUser
        let candidates: [(String, String)] = [
            (".gemini/antigravity/brain", "Antigravity"),
            (".gemini/antigravity-cli/brain", "Antigravity CLI"),
            (".gemini/antigravity-ide/brain", "Antigravity IDE")
        ]
        return candidates.compactMap { rel, label in
            let url = home.appendingPathComponent(rel)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                return (url, label)
            }
            return nil
        }
    }

    public func scanForSessions() {
        var found: [SessionInfo] = []
        let now = Date()

        for (root, sourceApp) in brainRoots {
            guard let dirs = try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for dir in dirs {
                let transcript = dir.appendingPathComponent(".system_generated/logs/transcript.jsonl")
                guard fm.fileExists(atPath: transcript.path) else { continue }
                let attrs = try? fm.attributesOfItem(atPath: transcript.path)
                let modDate = (attrs?[.modificationDate] as? Date) ?? Date.distantPast
                let convId = dir.lastPathComponent

                // Skip child subagents from top-level session list (they roll up into their parent!)
                if subagentParents[convId] != nil { continue }

                let existing = sessionsById[convId]
                let title = existing?.title ?? extractSessionTitle(from: transcript, fallbackId: convId)
                let isActive = now.timeIntervalSince(modDate) < 90.0

                let info = SessionInfo(
                    id: convId,
                    title: title,
                    transcriptPath: transcript,
                    brainDir: dir,
                    sourceApp: sourceApp,
                    lastModified: modDate,
                    isActive: isActive,
                    model: boardsBySession[convId]?.model ?? existing?.model,
                    stepCount: boardsBySession[convId]?.step ?? existing?.stepCount ?? 0
                )
                sessionsById[convId] = info
                found.append(info)
            }
        }

        found.sort { $0.lastModified > $1.lastModified }
        onSessionsUpdated?(found)
    }

    private func mostRecentRootSessionId() -> String? {
        if let watched = watchedSessionId, sessionsById[watched] != nil {
            return watched
        }
        return sessionsById.values
            .filter { subagentParents[$0.id] == nil }
            .sorted { $0.lastModified > $1.lastModified }
            .first?.id
    }

    private func pollActiveTranscripts() {
        guard let rootId = mostRecentRootSessionId(), let rootSession = sessionsById[rootId] else { return }

        // 1. Tail the active root session transcript
        tailTranscript(at: rootSession.transcriptPath, conversationId: rootId)

        // 2. Also tail any linked child subagent transcripts belonging to this root session!
        for (childId, meta) in subagentParents where meta.parentId == rootId {
            let childTranscript = rootSession.brainDir
                .deletingLastPathComponent()
                .appendingPathComponent(childId)
                .appendingPathComponent(".system_generated/logs/transcript.jsonl")
            if fm.fileExists(atPath: childTranscript.path) {
                tailTranscript(at: childTranscript, conversationId: childId)
            }
        }
    }

    private func tailTranscript(at url: URL, conversationId: String) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }

        let currentSize: UInt64
        do {
            currentSize = try handle.seekToEnd()
        } catch {
            return
        }

        let offset = fileOffsets[url] ?? 0
        if currentSize <= offset { return }

        do {
            try handle.seek(toOffset: offset)
            let newData = try handle.readToEnd() ?? Data()
            fileOffsets[url] = currentSize
            guard !newData.isEmpty else { return }

            var buffer = partialBuffers[url] ?? Data()
            buffer.append(newData)

            var lines: [Data] = []
            var startIndex = buffer.startIndex
            let newline = UInt8(ascii: "\n")

            while let nlIndex = buffer[startIndex...].firstIndex(of: newline) {
                let lineData = buffer[startIndex..<nlIndex]
                if !lineData.isEmpty {
                    lines.append(Data(lineData))
                }
                startIndex = buffer.index(after: nlIndex)
            }
            partialBuffers[url] = startIndex < buffer.endIndex ? Data(buffer[startIndex...]) : Data()

            guard !lines.isEmpty else { return }
            let isInitialBackfill = offset == 0
            processTranscriptLines(lines, conversationId: conversationId, isInitialBackfill: isInitialBackfill)
        } catch {
            return
        }
    }

    private func resolveOwner(for conversationId: String) -> (rootId: String, origin: EntryOrigin, agentId: String?, agentName: String?) {
        if let meta = subagentParents[conversationId] {
            return (meta.parentId, .agents, conversationId, meta.role)
        }
        return (conversationId, .core, nil, nil)
    }

    private func processTranscriptLines(_ lines: [Data], conversationId: String, isInitialBackfill: Bool) {
        let (rootId, origin, agentId, agentName) = resolveOwner(for: conversationId)
        var board = boardsBySession[rootId] ?? BoardState()
        let t = setup.strings
        var changed = false

        for lineData in lines {
            guard let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else { continue }
            let type = (json["type"] as? String) ?? ""
            let source = (json["source"] as? String) ?? ""
            let status = (json["status"] as? String) ?? ""
            let createdStr = (json["created_at"] as? String) ?? ""
            let stepIndex = (json["step_index"] as? Int) ?? 0
            let ts = parseTimestamp(createdStr) ?? Date().timeIntervalSince1970

            if type == "USER_INPUT" || source == "USER_EXPLICIT" {
                let content = (json["content"] as? String) ?? ""
                // Ignore system wakeup messages or subagent relay frames
                if content.contains("<SYSTEM_MESSAGE>") && !content.contains("<USER_REQUEST>") {
                    continue
                }
                if origin == .core {
                    // New user message resets per-turn faults (exact lot-map behavior!)
                    board.faults = [:]
                    BoardEngine.begin(
                        on: &board,
                        id: "tx-\(conversationId)-u-\(stepIndex)",
                        station: .you,
                        label: t.newMessage,
                        from: .inbound,
                        status: .ok,
                        startedAt: ts,
                        endedAt: ts
                    )
                    changed = true
                }
                continue
            }

            if type == "PLANNER_RESPONSE" {
                let model = (json["model"] as? String) ?? ""
                if !model.isEmpty && origin == .core {
                    handleModelSwitchIfNeeded(newModel: model, on: &board, at: ts)
                }

                // Token usage & Context Window Ring calculation
                let inputTokens = (json["input_tokens"] as? Int) ?? 0
                let cacheRead = (json["cache_read_tokens"] as? Int) ?? 0
                let outputTokens = (json["output_tokens"] as? Int) ?? 0
                let totalPromptTokens = inputTokens + cacheRead

                if origin == .core && totalPromptTokens > 0 {
                    let window = ActionClassifier.contextWindowTokens(for: board.model, mode: setup.contextWindow)
                    board.contextTokens = totalPromptTokens
                    board.contextPercent = min(100.0, (Double(totalPromptTokens) / Double(window)) * 100.0)

                    // Charge previous step's answered calls for context growth (`contextCost`)
                    if setup.contextCost {
                        let answered = pendingCostCalls[rootId] ?? []
                        if !answered.isEmpty {
                            BoardEngine.chargeContextGrowth(
                                on: &board,
                                callIds: answered,
                                before: lastContextTokens[rootId],
                                after: totalPromptTokens
                            )
                        }
                    }
                    pendingCostCalls[rootId] = []
                    lastContextTokens[rootId] = totalPromptTokens
                }

                // Model step entry
                board.step += 1
                let short = ActionClassifier.shortModel(model.isEmpty ? (board.model ?? "model") : model)
                let subLabel: String
                if origin == .agents {
                    let roleSuffix = setup.subagentNames ? (agentName ?? t.subagent) : t.subagent
                    subLabel = "\(short) · \(t.step(board.step)) · \(roleSuffix)"
                } else {
                    subLabel = "\(short) · \(t.step(board.step))"
                }

                closeRunningModelSteps(on: &board, agentId: agentId, at: ts)
                let estModelDuration = max(0.35, min(4.5, Double(max(outputTokens, 120)) / 320.0))
                BoardEngine.begin(
                    on: &board,
                    id: "tx-\(conversationId)-m-\(stepIndex)",
                    station: .model,
                    label: subLabel,
                    from: origin,
                    status: .ok,
                    startedAt: max(0, ts - estModelDuration),
                    endedAt: ts,
                    agentId: agentId,
                    agentName: agentName
                )

                // Tool calls emitted in this planner response
                let toolCalls = (json["tool_calls"] as? [[String: Any]]) ?? []
                if toolCalls.isEmpty {
                    // Planner finished without tool calls -> answer ready (or subagent done!)
                    if origin == .agents, let aid = agentId {
                        BoardEngine.retireAgent(on: &board, agentId: aid)
                    } else if status == "DONE" {
                        BoardEngine.begin(
                            on: &board,
                            id: "tx-\(conversationId)-done-\(stepIndex)",
                            station: .you,
                            label: t.answerReady,
                            from: .core,
                            status: .ok,
                            startedAt: ts,
                            endedAt: ts,
                            mark: .done
                        )
                    }
                } else {
                    var queue = pendingToolQueue[conversationId] ?? []
                    for (tIdx, call) in toolCalls.enumerated() {
                        let toolName = (call["name"] as? String) ?? "tool"
                        let rawArgs = (call["args"] as? [String: Any]) ?? [:]
                        var stringArgs: [String: String] = [:]
                        for (k, v) in rawArgs {
                            if let sv = v as? String {
                                stringArgs[k] = sv
                            } else {
                                stringArgs[k] = "\(v)"
                            }
                        }

                        let classified = ActionClassifier.classifyTool(
                            name: toolName,
                            args: stringArgs,
                            setup: setup,
                            from: origin
                        )
                        let entryId = "tx-\(conversationId)-t-\(stepIndex)-\(tIdx)"
                        let role = ActionClassifier.clean(
                            (stringArgs["Role"] ?? stringArgs["TypeName"] ?? classified.label).trimmingCharacters(in: CharacterSet(charactersIn: "\"")),
                            maxLength: 40
                        )
                        let isSpawn = toolName == "invoke_subagent"

                        BoardEngine.begin(
                            on: &board,
                            id: entryId,
                            station: classified.station,
                            label: classified.label,
                            from: origin,
                            status: .run,
                            startedAt: ts + Double(tIdx) * 0.015,
                            agentId: agentId,
                            agentName: agentName,
                            taskId: classified.isBackgroundCapable ? entryId : nil
                        )

                        queue.append((entryId: entryId, toolName: toolName, isSubagentSpawn: isSpawn, role: role))
                        if origin == .core {
                            pendingCostCalls[rootId, default: []].append(entryId)
                        }
                    }
                    pendingToolQueue[conversationId] = queue
                }

                changed = true
                continue
            }

            if type == "GENERIC" {
                let content = (json["content"] as? String) ?? ""
                var queue = pendingToolQueue[conversationId] ?? []
                if !queue.isEmpty {
                    let completed = queue.removeFirst()
                    pendingToolQueue[conversationId] = queue

                    let isError = detectToolError(in: content)
                    let finishStatus: EntryStatus = isError ? .err : .ok

                    // Check if this completed `invoke_subagent` returned a child conversationId!
                    if completed.isSubagentSpawn, let childId = extractConversationId(from: content) {
                        subagentParents[childId] = (parentId: rootId, role: completed.role)
                        if !board.agents.contains(childId) {
                            board.agents.append(childId)
                        }
                        board.agentNames[childId] = completed.role
                        // Keep the agent entry running until the child completes, or finish spawn call cleanly
                        BoardEngine.finish(on: &board, id: completed.entryId, status: finishStatus, endedAt: ts)
                    } else {
                        BoardEngine.finish(on: &board, id: completed.entryId, status: finishStatus, endedAt: ts)
                    }

                    // Detect hook/policy refusals (e.g. SHUNT GATE or sandbox policy block)
                    if content.contains("SHUNT GATE") || content.contains("not allowed by policy") {
                        BoardEngine.begin(
                            on: &board,
                            id: "tx-\(conversationId)-hook-\(stepIndex)",
                            station: .hooks,
                            label: content.contains("SHUNT GATE") ? t.stopped("read_file") : t.stopped(completed.toolName),
                            from: .inbound,
                            status: .block,
                            startedAt: ts,
                            endedAt: ts
                        )
                    }
                    changed = true
                }
            }
        }

        // During initial backfill of an older idle session, close stale orphaned `.run` entries older than 60s
        if isInitialBackfill {
            let now = Date().timeIntervalSince1970
            for idx in board.entries.indices {
                if board.entries[idx].status == .run && (now - board.entries[idx].startedAt) > 60 {
                    board.entries[idx].status = .ok
                    board.entries[idx].endedAt = board.entries[idx].startedAt + 0.5
                    changed = true
                }
            }
        }

        if changed {
            boardsBySession[rootId] = board
            if var info = sessionsById[rootId] {
                info.model = board.model
                info.stepCount = board.step
                sessionsById[rootId] = info
            }
            onBoardUpdated?(rootId, board)
        }
    }

    private func handleModelSwitchIfNeeded(newModel: String, on board: inout BoardState, at ts: TimeInterval) {
        if let prev = board.model, !prev.isEmpty, prev != newModel {
            let prevShort = ActionClassifier.shortModel(prev)
            let nextShort = ActionClassifier.shortModel(newModel)
            if prevShort != nextShort {
                board.switchedAt = ts
                BoardEngine.begin(
                    on: &board,
                    station: .model,
                    label: "\(prevShort) → \(nextShort)",
                    from: .core,
                    status: .ok,
                    startedAt: ts,
                    endedAt: ts,
                    mark: .switch,
                    uncounted: true
                )
            }
        }
        board.model = newModel
    }

    private func closeRunningModelSteps(on board: inout BoardState, agentId: String?, at ts: TimeInterval) {
        for idx in board.entries.indices {
            if board.entries[idx].station == .model && board.entries[idx].status == .run && board.entries[idx].agentId == agentId {
                board.entries[idx].status = .ok
                board.entries[idx].endedAt = max(board.entries[idx].startedAt, ts)
            }
        }
    }

    private func detectToolError(in content: String) -> Bool {
        if content.contains("Command exited with code 0") { return false }
        if content.contains("Command exited with code ") { return true }
        if content.contains("SHUNT GATE") { return true }
        if content.contains("not allowed by policy") { return true }
        if content.contains("Operation not permitted") && !content.contains("Command exited with code 0") { return true }
        if content.hasPrefix("Error:") || content.contains("\nError:") { return true }
        return false
    }

    private func extractConversationId(from content: String) -> String? {
        guard let range = content.range(of: #""conversationId"\s*:\s*"([0-9a-fA-F-]+)""#, options: .regularExpression) else {
            return nil
        }
        let match = String(content[range])
        let parts = match.split(separator: "\"")
        return parts.last.map(String.init)
    }

    private func extractSessionTitle(from transcriptUrl: URL, fallbackId: String) -> String {
        guard let handle = try? FileHandle(forReadingFrom: transcriptUrl) else {
            return "Session \(fallbackId.prefix(8))"
        }
        defer { try? handle.close() }
        let chunk = (try? handle.read(upToCount: 4096)) ?? Data()
        guard let text = String(data: chunk, encoding: .utf8),
              let firstLine = text.split(separator: "\n").first,
              let lineData = firstLine.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
              let content = json["content"] as? String else {
            return "Session \(fallbackId.prefix(8))"
        }
        let cleaned = content
            .replacingOccurrences(of: "<USER_REQUEST>", with: "")
            .replacingOccurrences(of: "</USER_REQUEST>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let firstSentence = cleaned.split(separator: "\n").first.map(String.init) ?? cleaned
        let safe = ActionClassifier.clean(firstSentence, maxLength: 38)
        return safe.isEmpty ? "Session \(fallbackId.prefix(8))" : safe
    }

    private func parseTimestamp(_ raw: String) -> TimeInterval? {
        if raw.isEmpty { return nil }
        if let d = isoFormatterWithFrac.date(from: raw) { return d.timeIntervalSince1970 }
        if let d = isoFormatterBasic.date(from: raw) { return d.timeIntervalSince1970 }
        return nil
    }
}

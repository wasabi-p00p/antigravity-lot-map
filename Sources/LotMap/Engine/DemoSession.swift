import Foundation

/// Choreographed animated replay showcasing every visual feature of Lot Map:
/// parallel file flights, Memory inbound hook pushes, subagent crew orbiting + cross-ring chords,
/// model-switch resonance, hook refusal fault badges, context ring progression, and answer-ready wave.
@MainActor
public final class DemoSessionPlayer {
    public var onBoardUpdated: ((BoardState) -> Void)?
    public var setup: MapSetup = MapSetup()

    private var timer: Timer?
    private var stepIndex: Int = 0
    private var board = BoardState()
    private var activeEntryIds: [String: String] = [:]

    public init() {}

    public func start() {
        stop()
        resetAndBegin()
        timer = Timer.scheduledTimer(withTimeInterval: 0.95, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advance()
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func resetAndBegin() {
        board = BoardState()
        board.model = "gemini-4-neon-high"
        board.contextPercent = 42
        activeEntryIds = [:]
        stepIndex = 0
        advance()
    }

    private func advance() {
        let now = Date().timeIntervalSince1970
        let t = setup.strings

        switch stepIndex {
        case 0:
            BoardEngine.begin(on: &board, station: .you, label: t.newMessage, from: .inbound, status: .ok, startedAt: now, endedAt: now)
        case 1:
            BoardEngine.begin(on: &board, station: .hooks, label: t.addedMemory(t.toMessage), from: .inbound, status: .ok, startedAt: now, endedAt: now)
            BoardEngine.begin(on: &board, station: .memory, label: t.records(3, shown: "#12 #48 #7"), from: .inbound, status: .ok, startedAt: now + 0.08, endedAt: now + 0.08)
        case 2:
            board.step = 1
            let id = BoardEngine.begin(on: &board, station: .model, label: "neon 4 high · \(t.step(1))", from: .core, status: .run, startedAt: now)
            activeEntryIds["m1"] = id
        case 3:
            if let m1 = activeEntryIds.removeValue(forKey: "m1") {
                BoardEngine.finish(on: &board, id: m1, status: .ok, endedAt: now)
            }
            board.contextPercent = 54
            let id = BoardEngine.begin(on: &board, station: .memory, label: "search nodes", from: .core, status: .run, startedAt: now)
            activeEntryIds["mem1"] = id
        case 4:
            if let mem1 = activeEntryIds.removeValue(forKey: "mem1") {
                BoardEngine.finish(on: &board, id: mem1, status: .ok, endedAt: now)
                BoardEngine.chargeContextGrowth(on: &board, callIds: [mem1], before: 100_000, after: 108_000)
            }
            board.step = 2
            BoardEngine.begin(on: &board, station: .model, label: "neon 4 high · \(t.step(2))", from: .core, status: .ok, startedAt: now - 0.6, endedAt: now)
            board.contextPercent = 66
            // 3 parallel file calls flying side by side!
            activeEntryIds["f1"] = BoardEngine.begin(on: &board, station: .files, label: "auth/tokens.ts", from: .core, status: .run, startedAt: now)
            activeEntryIds["f2"] = BoardEngine.begin(on: &board, station: .files, label: "auth/cookies.ts", from: .core, status: .run, startedAt: now + 0.03)
            activeEntryIds["f3"] = BoardEngine.begin(on: &board, station: .files, label: "auth/session.ts", from: .core, status: .run, startedAt: now + 0.06)
        case 5:
            let fIds = ["f1", "f2", "f3"].compactMap { activeEntryIds.removeValue(forKey: $0) }
            for fid in fIds { BoardEngine.finish(on: &board, id: fid, status: .ok, endedAt: now) }
            BoardEngine.chargeContextGrowth(on: &board, callIds: fIds, before: 108_000, after: 132_000)
            BoardEngine.begin(on: &board, station: .files, label: "Grep", from: .core, status: .ok, startedAt: now - 0.3, endedAt: now)
        case 6:
            board.step = 3
            BoardEngine.begin(on: &board, station: .model, label: "neon 4 high · \(t.step(3))", from: .core, status: .ok, startedAt: now - 0.5, endedAt: now)
            board.contextPercent = 71
            activeEntryIds["sh1"] = BoardEngine.begin(on: &board, station: .shell, label: "Run the whole test suite and print the ten slowest specs", from: .core, status: .run, startedAt: now)
        case 7:
            if let sh1 = activeEntryIds.removeValue(forKey: "sh1") {
                BoardEngine.finish(on: &board, id: sh1, status: .err, endedAt: now)
            }
            BoardEngine.begin(on: &board, station: .web, label: "docs.example.com", from: .core, status: .ok, startedAt: now - 0.5, endedAt: now)
            BoardEngine.begin(on: &board, station: .skills, label: "code-review", from: .core, status: .ok, startedAt: now - 0.2, endedAt: now)
        case 8:
            // Spawn 2 parallel subagents!
            board.contextPercent = 75
            activeEntryIds["ag1"] = BoardEngine.begin(on: &board, station: .agents, label: "Explore the test suite", from: .core, status: .run, startedAt: now, agentId: "sub-1", agentName: "Test Explorer")
            activeEntryIds["ag2"] = BoardEngine.begin(on: &board, station: .agents, label: "Read the cookie docs", from: .core, status: .run, startedAt: now + 0.05, agentId: "sub-2", agentName: "Docs Reader")
        case 9:
            // Subagents make cross-ring calls directly from Agents -> Model, Files, Network!
            activeEntryIds["sm1"] = BoardEngine.begin(on: &board, station: .model, label: "flash 4 · \(t.step(1)) · \(setup.subagentNames ? "Test Explorer" : t.subagent)", from: .agents, status: .run, startedAt: now, agentId: "sub-1")
            activeEntryIds["sm2"] = BoardEngine.begin(on: &board, station: .model, label: "flash 4 · \(t.step(1)) · \(setup.subagentNames ? "Docs Reader" : t.subagent)", from: .agents, status: .run, startedAt: now + 0.04, agentId: "sub-2")
            BoardEngine.begin(on: &board, station: .files, label: "tests/setup.ts", from: .agents, status: .ok, startedAt: now - 0.3, endedAt: now, agentId: "sub-1")
            BoardEngine.begin(on: &board, station: .web, label: "docs.example.com", from: .agents, status: .ok, startedAt: now - 0.4, endedAt: now, agentId: "sub-2")
        case 10:
            for key in ["sm1", "sm2", "ag1", "ag2"] {
                if let id = activeEntryIds.removeValue(forKey: key) {
                    BoardEngine.finish(on: &board, id: id, status: .ok, endedAt: now)
                }
            }
            BoardEngine.retireAgent(on: &board, agentId: "sub-1")
            BoardEngine.retireAgent(on: &board, agentId: "sub-2")
            // Model switch!
            board.model = "gemini-3-pro"
            board.switchedAt = now
            board.contextPercent = 78
            BoardEngine.begin(on: &board, station: .model, label: "neon 4 high → pro 3", from: .core, status: .ok, startedAt: now, endedAt: now, mark: .switch, uncounted: true)
        case 11:
            // Hook blocks a dangerous file operation
            BoardEngine.begin(on: &board, station: .hooks, label: setup.hookReasons ? "Blocked: recursive delete needs a review" : t.stopped("rm"), from: .inbound, status: .block, startedAt: now, endedAt: now)
            activeEntryIds["fdel"] = BoardEngine.begin(on: &board, station: .files, label: "Clear the build folder", from: .core, status: .run, startedAt: now + 0.05)
        case 12:
            if let fdel = activeEntryIds.removeValue(forKey: "fdel") {
                BoardEngine.finish(on: &board, id: fdel, status: .block, endedAt: now)
            }
            board.step = 5
            BoardEngine.begin(on: &board, station: .model, label: "pro 3 · \(t.step(5))", from: .core, status: .ok, startedAt: now - 0.5, endedAt: now)
            let sh2 = BoardEngine.begin(on: &board, station: .shell, label: "Run the whole test suite again now that cookies pass", from: .core, status: .ok, startedAt: now - 1.2, endedAt: now)
            BoardEngine.chargeContextGrowth(on: &board, callIds: [sh2], before: 150_000, after: 162_000)
        case 13:
            board.contextPercent = 85
            BoardEngine.begin(on: &board, station: .browser, label: "localhost:3000", from: .core, status: .ok, startedAt: now - 0.7, endedAt: now)
            BoardEngine.begin(on: &board, station: .web, label: "Push the branch", from: .core, status: .ok, startedAt: now - 0.9, endedAt: now)
        case 14:
            board.contextPercent = 87
            board.step = 6
            BoardEngine.begin(on: &board, station: .model, label: "pro 3 · \(t.step(6))", from: .core, status: .ok, startedAt: now - 0.4, endedAt: now)
            BoardEngine.begin(on: &board, station: .you, label: t.answerReady, from: .core, status: .ok, startedAt: now, endedAt: now, mark: .done)
        case 15, 16, 17:
            // Calm breathing pause at rest before looping
            break
        default:
            resetAndBegin()
            return
        }

        stepIndex += 1
        onBoardUpdated?(board)
    }

    // MARK: - Static Snapshot Presets (for deterministic visual QA & Art Director polish pass)

    public enum SnapshotScenario: String, CaseIterable {
        case working
        case agents
        case blocked
        case light
        case cobalt
    }

    public static func makeSnapshotBoard(scenario: SnapshotScenario, at now: TimeInterval, setup: MapSetup) -> BoardState {
        var b = BoardState()
        let t = setup.strings
        b.model = "gemini-4-neon-high"

        // Shared opening sequence
        BoardEngine.begin(on: &b, station: .you, label: t.newMessage, from: .inbound, status: .ok, startedAt: now - 18, endedAt: now - 18)
        BoardEngine.begin(on: &b, station: .hooks, label: t.addedMemory(t.toMessage), from: .inbound, status: .ok, startedAt: now - 17.5, endedAt: now - 17.5)
        BoardEngine.begin(on: &b, station: .memory, label: t.records(3, shown: "#12 #48 #7"), from: .inbound, status: .ok, startedAt: now - 17.2, endedAt: now - 17.2)
        BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 1", from: .core, status: .ok, startedAt: now - 16.5, endedAt: now - 15.5)
        let memId = BoardEngine.begin(on: &b, station: .memory, label: "search nodes", from: .core, status: .ok, startedAt: now - 14.8, endedAt: now - 14.1)
        BoardEngine.chargeContextGrowth(on: &b, callIds: [memId], before: 92_000, after: 104_000)
        BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 2", from: .core, status: .ok, startedAt: now - 13.5, endedAt: now - 12.9)

        switch scenario {
        case .working, .cobalt:
            b.contextPercent = 66
            let f1 = BoardEngine.begin(on: &b, station: .files, label: "auth/session.ts", from: .core, status: .run, startedAt: now - 0.36)
            let f2 = BoardEngine.begin(on: &b, station: .files, label: "auth/cookies.ts", from: .core, status: .run, startedAt: now - 0.32)
            let f3 = BoardEngine.begin(on: &b, station: .files, label: "auth/tokens.ts", from: .core, status: .run, startedAt: now - 0.28)
            _ = (f1, f2, f3)
            let grep = BoardEngine.begin(on: &b, station: .files, label: "Grep", from: .core, status: .ok, startedAt: now - 1.2, endedAt: now - 0.9)
            BoardEngine.chargeContextGrowth(on: &b, callIds: [grep], before: 104_000, after: 118_000)

        case .light:
            b.contextPercent = 71
            let g = BoardEngine.begin(on: &b, station: .files, label: "Grep", from: .core, status: .ok, startedAt: now - 10, endedAt: now - 7.8)
            BoardEngine.begin(on: &b, station: .files, label: "auth/tokens.ts", from: .core, status: .ok, startedAt: now - 7.7, endedAt: now - 7.4)
            BoardEngine.begin(on: &b, station: .files, label: "auth/cookies.ts", from: .core, status: .ok, startedAt: now - 7.3, endedAt: now - 7.1)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 3", from: .core, status: .ok, startedAt: now - 6.8, endedAt: now - 6.1)
            let tf = BoardEngine.begin(on: &b, station: .files, label: "tests/session.test.ts", from: .core, status: .ok, startedAt: now - 5.9, endedAt: now - 5.34)
            BoardEngine.begin(on: &b, station: .files, label: "tests/cookies.test.ts", from: .core, status: .ok, startedAt: now - 5.3, endedAt: now - 5.1)
            BoardEngine.chargeContextGrowth(on: &b, callIds: [g, tf], before: 104_000, after: 142_000)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 4", from: .core, status: .ok, startedAt: now - 4.8, endedAt: now - 4.2)
            BoardEngine.begin(on: &b, station: .shell, label: "Run the whole test suite and print the ten slowest specs", from: .core, status: .run, startedAt: now - 0.32)

        case .agents:
            b.contextPercent = 75
            BoardEngine.begin(on: &b, station: .files, label: "tests/session.test.ts", from: .core, status: .ok, startedAt: now - 11, endedAt: now - 10.4)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 4", from: .core, status: .ok, startedAt: now - 10, endedAt: now - 9.4)
            BoardEngine.begin(on: &b, station: .shell, label: "Run the whole test suite and print the ten slowest specs", from: .core, status: .err, startedAt: now - 9.2, endedAt: now - 7.7)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 5", from: .core, status: .ok, startedAt: now - 7.2, endedAt: now - 6.7)
            BoardEngine.begin(on: &b, station: .web, label: "docs.example.com", from: .core, status: .ok, startedAt: now - 6.4, endedAt: now - 5.8)
            BoardEngine.begin(on: &b, station: .skills, label: "code-review", from: .core, status: .ok, startedAt: now - 5.4, endedAt: now - 5.2)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high · step 6", from: .core, status: .ok, startedAt: now - 4.8, endedAt: now - 4.3)
            BoardEngine.begin(on: &b, station: .agents, label: "Explore the test suite", from: .core, status: .run, startedAt: now - 3.6, agentId: "s1", agentName: "Test Explorer")
            BoardEngine.begin(on: &b, station: .agents, label: "Read the cookie docs", from: .core, status: .run, startedAt: now - 3.4, agentId: "s2", agentName: "Docs Reader")
            BoardEngine.begin(on: &b, station: .files, label: "tests/setup.ts", from: .agents, status: .ok, startedAt: now - 2.1, endedAt: now - 1.8, agentId: "s1")
            BoardEngine.begin(on: &b, station: .web, label: "docs.example.com", from: .agents, status: .ok, startedAt: now - 1.4, endedAt: now - 0.9, agentId: "s2")
            BoardEngine.begin(on: &b, station: .model, label: "flash 4 · step 1 · subagent", from: .agents, status: .run, startedAt: now - 0.34, agentId: "s1")
            BoardEngine.begin(on: &b, station: .model, label: "flash 4 · step 1 · subagent", from: .agents, status: .run, startedAt: now - 0.24, agentId: "s2")

        case .blocked:
            b.model = "gemini-3-pro"
            b.switchedAt = now - 2.4
            b.contextPercent = 78
            BoardEngine.begin(on: &b, station: .shell, label: "Run the whole test suite and print the ten slowest specs", from: .core, status: .err, startedAt: now - 11, endedAt: now - 9.5)
            BoardEngine.begin(on: &b, station: .web, label: "docs.example.com", from: .core, status: .ok, startedAt: now - 8.8, endedAt: now - 8.2)
            BoardEngine.begin(on: &b, station: .skills, label: "code-review", from: .core, status: .ok, startedAt: now - 7.8, endedAt: now - 7.6)
            BoardEngine.begin(on: &b, station: .agents, label: "Read the cookie docs", from: .core, status: .ok, startedAt: now - 7.2, endedAt: now - 2.3)
            BoardEngine.begin(on: &b, station: .files, label: "docs/cookies.md", from: .core, status: .ok, startedAt: now - 5.1, endedAt: now - 4.4)
            BoardEngine.begin(on: &b, station: .model, label: "neon 4 high → pro 3", from: .core, status: .ok, startedAt: now - 2.4, endedAt: now - 2.4, mark: .switch, uncounted: true)
            BoardEngine.begin(on: &b, station: .model, label: "pro 3 · step 7", from: .core, status: .ok, startedAt: now - 2.0, endedAt: now - 1.4)
            BoardEngine.begin(on: &b, station: .hooks, label: "Blocked: recursive delete needs a review", from: .inbound, status: .block, startedAt: now - 0.35, endedAt: now - 0.35)
            BoardEngine.begin(on: &b, station: .files, label: "Clear the build folder", from: .core, status: .run, startedAt: now - 0.28)
        }

        return b
    }
}

import Foundation
import SwiftUI
import AppKit

/// Central ObservableObject bridging live Antigravity telemetry (TranscriptWatcher + HookListener),
/// persisted user settings, session selection, and interactive Demo Replay.
@MainActor
public final class AppState: ObservableObject {
    @Published public var setup: MapSetup {
        didSet {
            setup.save()
            transcriptWatcher.setup = setup
            demoPlayer.setup = setup
            applyWindowAlwaysOnTop()
        }
    }

    @Published public var sessions: [SessionInfo] = []
    @Published public var selectedSessionId: String? {
        didSet {
            transcriptWatcher.watchedSessionId = selectedSessionId
            if let sid = selectedSessionId {
                liveBoard = transcriptWatcher.board(for: sid)
            }
        }
    }

    @Published public var isDemoMode: Bool = false {
        didSet {
            if isDemoMode {
                demoPlayer.setup = setup
                demoPlayer.start()
            } else {
                demoPlayer.stop()
                refreshCurrentLiveBoard()
            }
        }
    }

    @Published public var liveBoard: BoardState = BoardState()
    @Published public var demoBoard: BoardState = BoardState()
    @Published public var selectedStation: StationId?
    @Published public var hoveredStation: StationId?
    @Published public var openRowId: String?
    @Published public var isSettingsPresented: Bool = false
    @Published public var isPluginInstalled: Bool = false
    @Published public var pluginStatusMessage: String?

    private let transcriptWatcher = TranscriptWatcher()
    private let hookListener = HookListener()
    private let demoPlayer = DemoSessionPlayer()

    public var activeBoard: BoardState {
        isDemoMode ? demoBoard : liveBoard
    }

    public var activeSession: SessionInfo? {
        if let sid = selectedSessionId {
            return sessions.first { $0.id == sid }
        }
        return sessions.first
    }

    public init() {
        let loaded = MapSetup.load()
        self.setup = loaded
        self.transcriptWatcher.setup = loaded
        self.demoPlayer.setup = loaded

        wireCallbacks()
        startMonitoring()
    }

    private func wireCallbacks() {
        transcriptWatcher.onSessionsUpdated = { [weak self] list in
            guard let self else { return }
            self.sessions = list
            if self.setup.autoFollowActive, let newest = list.first {
                if self.selectedSessionId != newest.id && self.selectedSessionId == nil {
                    self.liveBoard = self.transcriptWatcher.board(for: newest.id)
                }
            }
            if self.selectedSessionId == nil, let first = list.first {
                self.liveBoard = self.transcriptWatcher.board(for: first.id)
            }
        }

        transcriptWatcher.onBoardUpdated = { [weak self] sessionId, board in
            guard let self else { return }
            let target = self.selectedSessionId ?? self.sessions.first?.id
            if target == nil || target == sessionId || self.setup.autoFollowActive {
                if self.setup.autoFollowActive && self.selectedSessionId == nil {
                    self.liveBoard = board
                } else if target == sessionId {
                    self.liveBoard = board
                }
            }
        }

        hookListener.onEvent = { [weak self] payload in
            self?.transcriptWatcher.ingestHookEvent(payload)
        }

        demoPlayer.onBoardUpdated = { [weak self] board in
            self?.demoBoard = board
        }
    }

    public func startMonitoring() {
        transcriptWatcher.start()
        hookListener.start()
        isPluginInstalled = hookListener.isPluginInstalled
    }

    public func refreshCurrentLiveBoard() {
        transcriptWatcher.scanForSessions()
        if let sid = selectedSessionId ?? sessions.first?.id {
            liveBoard = transcriptWatcher.board(for: sid)
        }
    }

    public func selectAutoFollow() {
        setup.autoFollowActive = true
        selectedSessionId = nil
        refreshCurrentLiveBoard()
    }

    public func selectSession(_ id: String) {
        setup.autoFollowActive = false
        selectedSessionId = id
        isDemoMode = false
        liveBoard = transcriptWatcher.board(for: id)
    }

    public func toggleTheme() {
        switch setup.theme {
        case .dark: setup.theme = .light
        case .light: setup.theme = .dark
        case .auto: setup.theme = .light
        }
    }

    public func applyWindowAlwaysOnTop() {
        for window in NSApplication.shared.windows {
            if window.title == "Lot Map" || window.identifier?.rawValue == "lot-map-main" {
                window.level = setup.alwaysOnTop ? .floating : .normal
            }
        }
    }

    /// Installs the bundled Antigravity plugin (`plugin.json`, `hooks.json`, `hooks/emit.py`, `skills/lot-map/SKILL.md`)
    /// into `~/.gemini/config/plugins/lot-map/` so real-time Antigravity lifecycle hooks stream into Lot Map.
    public func installAntigravityPlugin() {
        let fm = FileManager.default
        let dest = hookListener.pluginDirectoryURL

        // Locate bundled plugin source (inside .app Resources or adjacent repo folder)
        let candidates: [URL] = [
            Bundle.main.resourceURL?.appendingPathComponent("antigravity-plugin/lot-map"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("antigravity-plugin/lot-map"),
            Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("antigravity-plugin/lot-map")
        ].compactMap { $0 }

        guard let source = candidates.first(where: { fm.fileExists(atPath: $0.appendingPathComponent("hooks.json").path) }) else {
            pluginStatusMessage = "Run scripts/install-plugin.sh from the repo folder."
            return
        }

        do {
            try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: dest.path) {
                try fm.removeItem(at: dest)
            }
            try fm.copyItem(at: source, to: dest)
            // Ensure emit.py is executable
            let emitPath = dest.appendingPathComponent("hooks/emit.py").path
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: emitPath)
            hookListener.refreshPluginStatus()
            isPluginInstalled = hookListener.isPluginInstalled
            pluginStatusMessage = "Installed! Hooks activate on the next Antigravity turn."
        } catch {
            pluginStatusMessage = "Could not install: \(error.localizedDescription)"
        }
    }
}

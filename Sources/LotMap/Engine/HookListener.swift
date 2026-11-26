import Foundation

/// Tails real-time lifecycle events emitted by the Antigravity `lot-map` plugin hooks
/// (`~/.gemini/antigravity/lot-map/events.jsonl`).
@MainActor
public final class HookListener {
    public var onEvent: ((HookEventPayload) -> Void)?
    public private(set) var isPluginInstalled: Bool = false

    private let fm = FileManager.default
    private var timer: Timer?
    private var offset: UInt64 = 0

    public var eventsFileURL: URL {
        fm.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/antigravity/lot-map/events.jsonl")
    }

    public var pluginDirectoryURL: URL {
        fm.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/config/plugins/lot-map")
    }

    public init() {
        refreshPluginStatus()
    }

    public func refreshPluginStatus() {
        let hooksFile = pluginDirectoryURL.appendingPathComponent("hooks.json")
        isPluginInstalled = fm.fileExists(atPath: hooksFile.path)
    }

    public func start() {
        stop()
        refreshPluginStatus()
        // Seek to end on launch so we only stream live events going forward
        if let attrs = try? fm.attributesOfItem(atPath: eventsFileURL.path),
           let size = attrs[.size] as? UInt64 {
            offset = size
        } else {
            offset = 0
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        guard fm.fileExists(atPath: eventsFileURL.path),
              let handle = try? FileHandle(forReadingFrom: eventsFileURL) else { return }
        defer { try? handle.close() }

        guard let end = try? handle.seekToEnd() else { return }
        if end < offset {
            offset = 0
        }
        if end == offset { return }

        do {
            try handle.seek(toOffset: offset)
            let data = try handle.readToEnd() ?? Data()
            offset = end
            guard let text = String(data: data, encoding: .utf8) else { return }
            let decoder = JSONDecoder()
            for line in text.split(separator: "\n") {
                guard let lineData = line.data(using: .utf8),
                      let payload = try? decoder.decode(HookEventPayload.self, from: lineData) else { continue }
                onEvent?(payload)
            }
        } catch {
            return
        }
    }
}

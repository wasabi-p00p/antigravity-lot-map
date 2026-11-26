import SwiftUI
import AppKit

@main
struct LotMapLauncher {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--snapshot"), idx + 1 < args.count {
            let outDir = args[idx + 1]
            renderSnapshots(to: outDir)
            exit(0)
        }
        if let idx = args.firstIndex(of: "--render-iconset"), idx + 1 < args.count {
            let outDir = args[idx + 1]
            renderIconset(to: outDir)
            exit(0)
        }
        LotMapSwiftUIApp.main()
    }

    /// Renders deterministic 2x Retina PNG snapshots of every key state for Art Director visual review.
    @MainActor
    static func renderSnapshots(to directory: String) {
        let fm = FileManager.default
        let dirURL = URL(fileURLWithPath: directory)
        try? fm.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let now: TimeInterval = 1_764_200_000.0
        let specs: [(String, DemoSessionPlayer.SnapshotScenario, MapTheme, PalettePreset, MapLayout)] = [
            ("snapshot-working-dark.png", .working, .dark, .classic, .youTop),
            ("snapshot-agents-dark.png", .agents, .dark, .classic, .youTop),
            ("snapshot-blocked-dark.png", .blocked, .dark, .classic, .youTop),
            ("snapshot-light.png", .light, .light, .classic, .youTop),
            ("snapshot-cobalt.png", .cobalt, .dark, .cobalt, .youTop),
            ("snapshot-turned.png", .working, .dark, .classic, .youBottom)
        ]

        for (filename, scenario, theme, preset, layout) in specs {
            let state = AppState()
            state.setup.theme = theme
            state.setup.preset = preset
            state.setup.layout = layout
            state.setup.coreName = "AGY"
            state.setup.contextCost = true
            state.setup.hookReasons = true
            state.setup.subagentNames = false
            let board = DemoSessionPlayer.makeSnapshotBoard(scenario: scenario, at: now, setup: state.setup)

            let view = MainContentView(
                state: state,
                frozenNow: now,
                overrideBoard: board,
                isSnapshotMode: true
            )
            .frame(width: 490, height: 820)

            let renderer = ImageRenderer(content: view)
            renderer.scale = 2.0
            if let cgImage = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: cgImage)
                if let png = rep.representation(using: .png, properties: [:]) {
                    let target = dirURL.appendingPathComponent(filename)
                    try? png.write(to: target)
                    print("Wrote \(target.path)")
                }
            }
        }
    }

    @MainActor
    static func renderIconset(to directory: String) {
        let dirURL = URL(fileURLWithPath: directory)
        try? FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let mappings: [(String, Int)] = [
            ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
        ]

        for (name, px) in mappings {
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            ) else { continue }
            rep.size = NSSize(width: px, height: px)
            NSGraphicsContext.saveGraphicsState()
            guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else { continue }
            NSGraphicsContext.current = nsCtx
            let ctx = nsCtx.cgContext
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldAntialias(true)
            let scale = CGFloat(px) / 128.0
            ctx.scaleBy(x: scale, y: scale)

            // Rounded obsidian tile
            let tile = CGPath(roundedRect: CGRect(x: 8, y: 8, width: 112, height: 112), cornerWidth: 26, cornerHeight: 26, transform: nil)
            ctx.addPath(tile)
            ctx.setFillColor(CGColor(srgbRed: 0.039, green: 0.047, blue: 0.067, alpha: 1))
            ctx.fillPath()
            ctx.addPath(tile)
            ctx.setStrokeColor(CGColor(srgbRed: 0.153, green: 0.173, blue: 0.212, alpha: 1))
            ctx.setLineWidth(1.8)
            ctx.strokePath()

            // Dashed radar ring
            ctx.setLineDash(phase: 0, lengths: [3, 6])
            ctx.setStrokeColor(CGColor(srgbRed: 0.153, green: 0.173, blue: 0.212, alpha: 0.85))
            ctx.setLineWidth(1.2)
            ctx.strokeEllipse(in: CGRect(x: 24, y: 24, width: 80, height: 80))
            ctx.setLineDash(phase: 0, lengths: [])

            let stations: [(CGFloat, CGFloat, Bool, Bool)] = [
                (64, 104, true, false),
                (98, 84, true, true),
                (98, 44, true, false),
                (64, 24, false, false),
                (30, 44, true, false),
                (30, 84, false, false),
            ]
            for (x, y, lit, isMem) in stations {
                ctx.move(to: CGPoint(x: 64, y: 64))
                ctx.addLine(to: CGPoint(x: x, y: y))
                if isMem {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.384, green: 0.780, blue: 0.729, alpha: 0.85))
                    ctx.setLineWidth(2.2)
                } else if lit {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.882, green: 0.675, blue: 0.431, alpha: 0.85))
                    ctx.setLineWidth(2.2)
                } else {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.153, green: 0.173, blue: 0.212, alpha: 0.9))
                    ctx.setLineWidth(1.4)
                }
                ctx.strokePath()
            }
            for (x, y, lit, isMem) in stations {
                let r: CGFloat = 6.2
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                ctx.setFillColor(CGColor(srgbRed: 0.071, green: 0.082, blue: 0.110, alpha: 1))
                ctx.fillEllipse(in: rect)
                if isMem {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.384, green: 0.780, blue: 0.729, alpha: 1))
                } else if lit {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.941, green: 0.773, blue: 0.584, alpha: 1))
                } else {
                    ctx.setStrokeColor(CGColor(srgbRed: 0.24, green: 0.27, blue: 0.33, alpha: 1))
                }
                ctx.setLineWidth(1.8)
                ctx.strokeEllipse(in: rect)
            }

            // Core + context arc
            ctx.setFillColor(CGColor(srgbRed: 0.071, green: 0.082, blue: 0.110, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: 42, y: 42, width: 44, height: 44))
            ctx.setStrokeColor(CGColor(srgbRed: 0.18, green: 0.21, blue: 0.26, alpha: 1))
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: CGRect(x: 42, y: 42, width: 44, height: 44))

            ctx.addArc(center: CGPoint(x: 64, y: 64), radius: 26, startAngle: .pi / 2, endAngle: -.pi * 0.95, clockwise: true)
            ctx.setStrokeColor(CGColor(srgbRed: 0.882, green: 0.675, blue: 0.431, alpha: 1))
            ctx.setLineWidth(3.0)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.setFillColor(CGColor(srgbRed: 0.941, green: 0.773, blue: 0.584, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: 58, y: 58, width: 12, height: 12))

            NSGraphicsContext.restoreGraphicsState()
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: dirURL.appendingPathComponent(name))
            }
        }
    }
}

struct LotMapSwiftUIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("Lot Map") {
            MainContentView(state: state)
                .frame(minWidth: 400, idealWidth: 490, minHeight: 620, idealHeight: 820)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 490, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Map") {
                Button(state.isDemoMode ? "Stop Demo Replay" : "Play Interactive Demo") {
                    state.isDemoMode.toggle()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])

                Button("Toggle Dark / Light Theme") {
                    state.toggleTheme()
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button(state.setup.alwaysOnTop ? "Unpin Window" : "Float Always on Top") {
                    state.setup.alwaysOnTop.toggle()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Divider()

                Button("Refresh Sessions") {
                    state.refreshCurrentLiveBoard()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Clear Station Filter") {
                    state.selectedStation = nil
                }
                .keyboardShortcut(.escape, modifiers: [])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

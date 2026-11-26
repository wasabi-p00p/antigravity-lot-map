import SwiftUI

/// Master view uniting the whisper-quiet top bar, the radial LotMapCanvas, and the monospace ActivityFeedView.
public struct MainContentView: View {
    @ObservedObject public var state: AppState
    @Environment(\.colorScheme) private var systemColorScheme
    public var frozenNow: TimeInterval?
    public var overrideBoard: BoardState?
    public var isSnapshotMode: Bool

    public init(
        state: AppState,
        frozenNow: TimeInterval? = nil,
        overrideBoard: BoardState? = nil,
        isSnapshotMode: Bool = false
    ) {
        self.state = state
        self.frozenNow = frozenNow
        self.overrideBoard = overrideBoard
        self.isSnapshotMode = isSnapshotMode
    }

    private var resolvedPalette: LotPalette {
        state.setup.resolvedPalette(systemIsDark: systemColorScheme == .dark)
    }

    public var body: some View {
        let palette = resolvedPalette
        let board = overrideBoard ?? state.activeBoard

        GeometryReader { geo in
            // Iconic vertical rhythm matching lot-map: ~55% radial map, ~45% crisp monospace activity feed
            let availableH = max(320, geo.size.height - 36)
            let maxMapHeight = min(availableH * 0.56, (geo.size.width - 16) * (LotMapCanvas.logicalH / LotMapCanvas.logicalW))

            VStack(spacing: 0) {
                HeaderBarView(state: state, palette: palette, isSnapshotMode: isSnapshotMode)

                LotMapCanvas(
                    board: board,
                    setup: state.setup,
                    palette: palette,
                    selectedStation: $state.selectedStation,
                    hoveredStation: $state.hoveredStation,
                    frozenNow: frozenNow
                )
                .frame(maxWidth: .infinity)
                .frame(height: max(220, maxMapHeight))
                .padding(.horizontal, 8)

                ActivityFeedView(
                    board: board,
                    setup: state.setup,
                    palette: palette,
                    selectedStation: $state.selectedStation,
                    hoveredStation: $state.hoveredStation,
                    openRowId: $state.openRowId,
                    isSnapshotMode: isSnapshotMode
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.groundColor)
        }
        .preferredColorScheme(preferredScheme)
        .onChange(of: state.setup.theme) { _, _ in syncWindowChrome(palette: resolvedPalette) }
        .onChange(of: state.setup.preset) { _, _ in syncWindowChrome(palette: resolvedPalette) }
        .onAppear { syncWindowChrome(palette: resolvedPalette) }
    }

    private var preferredScheme: ColorScheme? {
        switch state.setup.theme {
        case .auto: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }

    private func syncWindowChrome(palette: LotPalette) {
        guard !isSnapshotMode else { return }
        DispatchQueue.main.async {
            for window in NSApplication.shared.windows {
                window.backgroundColor = NSColor(hex: palette.ground)
                window.isOpaque = true
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                window.styleMask.insert(.fullSizeContentView)
                window.level = state.setup.alwaysOnTop ? .floating : .normal
            }
        }
    }
}

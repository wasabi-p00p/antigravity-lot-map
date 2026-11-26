import SwiftUI

/// Ultra-calm, seamless top bar integrated into the macOS titlebar area.
/// Respects Principle #5 ("A calm map"): whisper-quiet muted typography and subtle icons that stay out of the way.
public struct HeaderBarView: View {
    @ObservedObject public var state: AppState
    public let palette: LotPalette
    public var isSnapshotMode: Bool = false

    public var body: some View {
        HStack(spacing: 8) {
            if isSnapshotMode {
                // Subtle macOS traffic-light placeholder dots for visual balance in snapshots
                HStack(spacing: 6.5) {
                    Circle().fill(palette.lineColor.opacity(0.65)).frame(width: 9.5, height: 9.5)
                    Circle().fill(palette.lineColor.opacity(0.65)).frame(width: 9.5, height: 9.5)
                    Circle().fill(palette.lineColor.opacity(0.65)).frame(width: 9.5, height: 9.5)
                }
                .padding(.leading, 4)
            } else {
                Spacer().frame(width: 66)
            }

            if isSnapshotMode {
                sessionPillLabel
                    .frame(maxWidth: 230, alignment: .leading)
            } else {
                Menu {
                    Button {
                        state.isDemoMode = false
                        state.selectAutoFollow()
                    } label: {
                        Label(
                            "Auto-follow active session",
                            systemImage: (!state.isDemoMode && state.selectedSessionId == nil) ? "checkmark.circle.fill" : "bolt.horizontal"
                        )
                    }

                    if !state.sessions.isEmpty {
                        Divider()
                        ForEach(state.sessions.prefix(12)) { session in
                            Button {
                                state.selectSession(session.id)
                            } label: {
                                let activeMark = session.isActive ? "● " : ""
                                let modelPart = session.model.map { " · \(ActionClassifier.shortModel($0))" } ?? ""
                                Text("\(activeMark)\(session.title)\(modelPart)")
                            }
                        }
                    }

                    Divider()
                    Button {
                        state.isDemoMode.toggle()
                    } label: {
                        Label(
                            state.isDemoMode ? "Stop Demo Replay" : "Play Interactive Demo",
                            systemImage: state.isDemoMode ? "stop.circle" : "play.circle"
                        )
                    }

                    Button {
                        state.refreshCurrentLiveBoard()
                    } label: {
                        Label("Refresh Sessions", systemImage: "arrow.clockwise")
                    }
                } label: {
                    sessionPillLabel
                }
                .menuStyle(.borderlessButton)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 235, alignment: .leading)
            }

            Spacer(minLength: 8)

            // Whisper-quiet utility actions
            HStack(spacing: 5) {
                headerIconButton(
                    systemName: state.isDemoMode ? "stop.fill" : "play.fill",
                    isActive: state.isDemoMode,
                    help: state.isDemoMode ? "Stop Demo Replay" : "Play Demo Replay"
                ) {
                    state.isDemoMode.toggle()
                }

                headerIconButton(
                    systemName: state.setup.alwaysOnTop ? "pin.fill" : "pin",
                    isActive: state.setup.alwaysOnTop,
                    help: "Float Always on Top"
                ) {
                    state.setup.alwaysOnTop.toggle()
                }

                headerIconButton(
                    systemName: state.setup.theme == .light ? "moon.fill" : "sun.max",
                    isActive: false,
                    help: "Toggle Dark / Light Theme"
                ) {
                    state.toggleTheme()
                }

                headerIconButton(
                    systemName: "slider.horizontal.3",
                    isActive: state.isSettingsPresented,
                    help: "Map Options"
                ) {
                    state.isSettingsPresented.toggle()
                }
                .popover(isPresented: $state.isSettingsPresented, arrowEdge: .bottom) {
                    SettingsPopoverView(state: state, palette: palette)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
    }

    private var sessionPillLabel: some View {
        HStack(spacing: 6) {
            statusBeacon
            Text(sessionDisplayLabel)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundColor(palette.ashColor)
                .lineLimit(1)
                .truncationMode(.tail)
            Image(systemName: "chevron.down")
                .font(.system(size: 7.5, weight: .semibold))
                .foregroundColor(palette.dimColor)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(palette.raisedColor.opacity(0.75))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(palette.lineColor.opacity(0.55), lineWidth: 0.75)
                )
        )
    }

    private var statusBeacon: some View {
        let isRunning = state.activeBoard.entries.contains { $0.status == .run }
        let color: Color = {
            if state.isDemoMode { return palette.accentColor }
            if isRunning { return palette.memColor }
            if state.activeSession?.isActive == true { return palette.memColor.opacity(0.75) }
            return palette.dimColor
        }()

        return Circle()
            .fill(color)
            .frame(width: 6, height: 6)
            .shadow(color: isRunning ? color.opacity(0.75) : .clear, radius: 3)
    }

    private var sessionDisplayLabel: String {
        if isSnapshotMode {
            return "antigravity · live"
        }
        if state.isDemoMode {
            return "demo · replay"
        }
        if let active = state.activeSession {
            return active.title
        }
        return "antigravity · waiting"
    }

    private func headerIconButton(
        systemName: String,
        isActive: Bool,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(isActive ? palette.hotColor : palette.dimColor)
                .frame(width: 24, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isActive ? palette.raisedColor : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(isActive ? palette.lineColor.opacity(0.7) : Color.clear, lineWidth: 0.75)
                        )
                )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

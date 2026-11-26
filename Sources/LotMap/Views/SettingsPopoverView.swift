import SwiftUI

/// Native macOS Settings Popover exposing all `lot-map` customization options with instant live preview.
public struct SettingsPopoverView: View {
    @ObservedObject public var state: AppState
    public let palette: LotPalette

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack {
                    Text("LOT MAP OPTIONS")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(palette.boneColor)
                    Spacer()
                    Button("Reset") {
                        state.setup = MapSetup()
                    }
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(palette.dimColor)
                    .buttonStyle(.plain)
                }

                Divider().overlay(palette.lineColor)

                // Appearance Section
                sectionTitle("APPEARANCE")

                HStack {
                    label("Theme")
                    Spacer()
                    Picker("", selection: $state.setup.theme) {
                        ForEach(MapTheme.allCases) { t in
                            Text(t.displayName).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }

                HStack {
                    label("Palette")
                    Spacer()
                    Picker("", selection: $state.setup.preset) {
                        ForEach(PalettePreset.allCases) { p in
                            Text(p.displayName).tag(p)
                        }
                    }
                    .frame(width: 150)
                }

                HStack {
                    label("Core Name")
                    Spacer()
                    TextField("AGY", text: $state.setup.coreName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11.5, design: .monospaced))
                        .frame(width: 120)
                }

                VStack(alignment: .leading, spacing: 4) {
                    label("Custom Colors (name=#rrggbb)")
                    TextField("accent=#7fb4ff,active=#b8d6ff", text: $state.setup.customColors)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 10.5, design: .monospaced))
                }

                Divider().overlay(palette.lineColor)

                // Map & Feed Section
                sectionTitle("MAP & FEED")

                HStack {
                    label("Language")
                    Spacer()
                    Picker("", selection: $state.setup.language) {
                        ForEach(MapLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .frame(width: 150)
                }

                HStack {
                    label("Ring Orientation")
                    Spacer()
                    Picker("", selection: $state.setup.layout) {
                        ForEach(MapLayout.allCases) { lay in
                            Text(lay.displayName).tag(lay)
                        }
                    }
                    .frame(width: 150)
                }

                HStack {
                    label("Motion")
                    Spacer()
                    Picker("", selection: $state.setup.motion) {
                        ForEach(MapMotion.allCases) { m in
                            Text(m.displayName).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                }

                HStack {
                    label("Feed Text Size")
                    Spacer()
                    Picker("", selection: $state.setup.textSize) {
                        ForEach(FeedTextSize.allCases) { s in
                            Text(s.displayName).tag(s)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 185)
                }

                HStack {
                    label("Context Ring Scale")
                    Spacer()
                    Picker("", selection: $state.setup.contextWindow) {
                        ForEach(ContextWindowMode.allCases) { w in
                            Text(w.displayName).tag(w)
                        }
                    }
                    .frame(width: 155)
                }

                Toggle("Show context cost (+tokens)", isOn: $state.setup.contextCost)
                    .font(.system(size: 11.5))
                Toggle("Show subagent role on steps", isOn: $state.setup.subagentNames)
                    .font(.system(size: 11.5))
                Toggle("Show hook refusal reasons", isOn: $state.setup.hookReasons)
                    .font(.system(size: 11.5))
                Toggle("Float window always on top", isOn: $state.setup.alwaysOnTop)
                    .font(.system(size: 11.5))

                Divider().overlay(palette.lineColor)

                // Antigravity Telemetry Integration
                sectionTitle("ANTIGRAVITY TELEMETRY")

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Circle().fill(palette.memColor).frame(width: 6, height: 6)
                        Text("Live Transcript Watcher: Active")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.boneColor)
                    }

                    HStack(spacing: 6) {
                        Circle()
                            .fill(state.isPluginInstalled ? palette.memColor : palette.accentColor)
                            .frame(width: 6, height: 6)
                        Text(state.isPluginInstalled ? "Antigravity Hooks Plugin: Installed" : "Antigravity Hooks Plugin: Optional")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.ashColor)
                    }

                    Button {
                        state.installAntigravityPlugin()
                    } label: {
                        Text(state.isPluginInstalled ? "Reinstall Antigravity Hooks Plugin" : "Install Antigravity Hooks Plugin")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(palette.raisedColor)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .stroke(palette.accentColor.opacity(0.6), lineWidth: 1)
                                    )
                            )
                            .foregroundColor(palette.hotColor)
                    }
                    .buttonStyle(.plain)

                    if let msg = state.pluginStatusMessage {
                        Text(msg)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(palette.dimColor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
        }
        .frame(width: 340, height: 510)
        .background(palette.groundColor)
        .preferredColorScheme(state.setup.theme == .light ? .light : .dark)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(1.1)
            .foregroundColor(palette.dimColor)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundColor(palette.ashColor)
    }
}

# Lot Map for Antigravity

A native macOS live work-map application and Antigravity plugin adapted from [`alexeyw/lot-map`](https://github.com/alexeyw/lot-map). Every model step, file read/edit, shell command, web/MCP call, browser action, memory lookup, skill, hook, and subagent lights up its station on a calm radial map in real time.

## Screenshots

| At work | Subagents | Hook blocked |
| --- | --- | --- |
| ![At work](docs/map-working.png) | ![Subagents](docs/map-agents.png) | ![Hook blocked](docs/map-blocked.png) |

| Light theme | Cobalt Slate | You at bottom |
| --- | --- | --- |
| ![Light theme](docs/map-light.png) | ![Cobalt Slate](docs/map-cobalt.png) | ![You at bottom](docs/map-turned.png) |

## Highlights

- **Native macOS App (`LotMap.app`)**: Built in pure Swift + SwiftUI + hardware-accelerated CoreGraphics `Canvas` at Retina DPI and 60–120fps — zero Electron overhead, instant launch, seamless obsidian/parchment window chrome, and optional Always-on-Top floating mode beside Antigravity.
- **Zero-Setup Live Monitoring + Real-Time Hooks**:
  - **Live Transcript Watcher**: Automatically discovers and incrementally tails Antigravity transcripts under `~/.gemini/antigravity/brain/*/transcript.jsonl` (App, CLI, and IDE), extracts token counts for the Context Window Ring, computes per-call/per-station `contextCost`, and links child subagent transcripts so subagents orbit the `Agents` station and fire pulses directly from `Agents` to their target stations.
  - **Optional Antigravity Hooks Plugin** (`antigravity-plugin/lot-map/`): Non-intrusive `SessionStart`, `PreInvocation`, `PostToolUse`, `PostInvocation`, and `Stop` hooks that stream real-time lifecycle events locally while always returning `{}` (never altering inputs, context, or permission decisions).
- **100% Local & Privacy-First**: Makes zero network requests and keeps only safe labels (last 2 path segments, hostnames, tool names, summaries) — never file contents, prompts, or secrets.
- **Full `lot-map` Customization**: Dark / Light / Auto themes, curated palettes (Classic, Cobalt Slate, Phosphor, Antigravity) + custom `name=#rrggbb` overrides, 8 languages (`en`, `ru`, `es`, `fr`, `de`, `it`, `pt`, `vi`), `you-top` / `you-bottom` ring orientation, reduced motion, custom core name, context cost deltas, interactive station filtering, and a built-in Demo Replay.

## Build & Run

```bash
# Build native release LotMap.app bundle (with custom .icns icon)
./scripts/build-app.sh

# Launch the app
open build/LotMap.app
```

## Install the Antigravity Hooks Plugin (Optional)

You can click **Install Antigravity Hooks Plugin** inside the app's Settings popover (`⚙`), or run:

```bash
./scripts/install-plugin.sh
```

This installs `antigravity-plugin/lot-map` into `~/.gemini/config/plugins/lot-map/`, where Antigravity loads it automatically on the next turn.

## Keyboard Shortcuts

- `⌘⇧D` — Toggle Interactive Demo Replay
- `⌘⇧T` — Toggle Dark / Light Theme
- `⌘⇧P` — Toggle Always-on-Top floating window
- `⌘R` — Refresh discovered Antigravity sessions
- `Esc` — Clear active station filter

## License

[MIT](LICENSE) — adapted from [`alexeyw/lot-map`](https://github.com/alexeyw/lot-map).

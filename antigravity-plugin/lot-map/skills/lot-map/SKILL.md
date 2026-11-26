---
name: lot-map
description: Launch or inspect the native Lot Map macOS application showing a live radial work map of Antigravity agent activity.
---

# Lot Map for Antigravity

When the user asks to open, launch, or inspect Lot Map:

1. Check if `LotMap.app` is installed in `/Applications/LotMap.app` or built in the workspace `build/LotMap.app`.
2. Launch it with `open -a LotMap` (or `open /path/to/LotMap.app`).
3. Confirm that live monitoring is active: Lot Map automatically tails Antigravity transcripts under `~/.gemini/antigravity/brain/` and streams real-time hook events from `~/.gemini/antigravity/lot-map/events.jsonl`.

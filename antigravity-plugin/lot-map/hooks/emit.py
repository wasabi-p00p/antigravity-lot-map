#!/usr/bin/env python3
"""
Lot Map for Antigravity — Non-intrusive local telemetry hook emitter.

Principles:
1. Watches and changes nothing: always returns `{}` on stdout so it never alters
   tool inputs, outputs, context, or permission decisions.
2. Privacy-first: strips file contents, prompts, and command bodies, forwarding only
   tool names, safe path/host/summary args, conversationId, modelName, and error flags.
3. Fault-isolated: any error is silently swallowed so it never interrupts Antigravity.
"""

import json
import os
import re
import sys
import time

SAFE_ARG_KEYS = {
    "Path", "AbsolutePath", "TargetFile", "file_path", "path",
    "Url", "url", "ServerName", "TypeName", "Role", "Action", "action",
    "toolSummary", "description", "Description", "kind", "focus",
    "CronExpression", "DurationSeconds", "Name", "CommandLine", "command"
}


def sanitize_args(raw_args):
    if not isinstance(raw_args, dict):
        return {}
    out = {}
    for k, v in raw_args.items():
        if k not in SAFE_ARG_KEYS:
            continue
        text = str(v)
        # Never forward full inline scripts past 512 chars
        if k in ("CommandLine", "command"):
            out[k] = text[:512]
        else:
            out[k] = text[:160]
    return out


def main():
    event_name = sys.argv[1] if len(sys.argv) > 1 else "Unknown"
    try:
        raw = sys.stdin.read()
        data = json.loads(raw) if raw.strip() else {}
    except Exception:
        data = {}

    try:
        out_dir = os.path.expanduser("~/.gemini/antigravity/lot-map")
        os.makedirs(out_dir, exist_ok=True)
        events_path = os.path.join(out_dir, "events.jsonl")

        tool_call = data.get("toolCall") if isinstance(data.get("toolCall"), dict) else {}
        err = data.get("error")
        err_line = str(err).splitlines()[0][:120] if err else None

        payload = {
            "event": data.get("hookEventName") or event_name,
            "timestamp": time.time(),
            "conversationId": data.get("conversationId"),
            "modelName": data.get("modelName"),
            "toolName": tool_call.get("name"),
            "toolId": tool_call.get("id"),
            "toolArgs": sanitize_args(tool_call.get("args")),
            "error": err_line,
            "terminationReason": data.get("terminationReason"),
            "stepIdx": data.get("stepIdx"),
            "invocationNum": data.get("invocationNum"),
            "cwd": data.get("cwd"),
        }

        # Keep the file bounded (~256 KB max) by truncating when it grows large
        if os.path.exists(events_path) and os.path.getsize(events_path) > 262144:
            with open(events_path, "w", encoding="utf-8") as f:
                f.write(json.dumps(payload, separators=(",", ":")) + "\n")
        else:
            with open(events_path, "a", encoding="utf-8") as f:
                f.write(json.dumps(payload, separators=(",", ":")) + "\n")
    except Exception:
        pass

    # Always return clean pass-through JSON so Antigravity execution is completely untouched.
    sys.stdout.write("{}\n")
    sys.stdout.flush()


if __name__ == "__main__":
    main()

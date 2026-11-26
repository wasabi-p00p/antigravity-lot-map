import Foundation

public struct ClassifiedAction: Sendable {
    public let station: StationId
    public let label: String
    public let origin: EntryOrigin
    public let isBackgroundCapable: Bool

    public init(station: StationId, label: String, origin: EntryOrigin = .core, isBackgroundCapable: Bool = false) {
        self.station = station
        self.label = label
        self.origin = origin
        self.isBackgroundCapable = isBackgroundCapable
    }
}

/// Privacy-first classifier adapted from `lot-map/hooks/classify.ts` for Antigravity tools, MCP servers, and shell commands.
/// Extracts only safe names (last 2 path segments, hostname, tool name, or short summary) — never file contents, queries, or secrets.
public enum ActionClassifier {
    private static let fileWords: Set<String> = [
        "cat", "head", "tail", "sed", "grep", "rg", "find", "ls", "wc", "cp", "mv",
        "mkdir", "touch", "diff", "cmp", "sort", "uniq", "cut", "tr", "awk", "tee",
        "stat", "file", "du", "tree", "ln", "basename", "dirname", "realpath", "jq", "rm", "rmdir"
    ]

    private static let neutralWords: Set<String> = [
        "echo", "printf", "cd", "export", "true", "false", ":", "set", "pwd", "sleep",
        "which", "test", "[", "[[", "read", "local", "declare", "readonly", "unset", "wait"
    ]

    private static let netWords: Set<String> = [
        "curl", "wget", "gh", "ssh", "scp", "sftp", "ftp", "rsync", "nc", "ncat",
        "telnet", "ping", "dig", "nslookup", "nmap", "http", "https", "kubectl",
        "aws", "gcloud", "az", "uvx"
    ]

    private static let netSubcommands: [String: Set<String>] = [
        "git": ["push", "pull", "fetch", "clone", "ls-remote", "submodule", "remote"],
        "npm": ["install", "i", "ci", "add", "update", "publish", "view", "audit", "exec", "x"],
        "pnpm": ["install", "i", "add", "update", "publish", "dlx"],
        "yarn": ["install", "add", "upgrade", "publish", "dlx"],
        "bun": ["install", "i", "add", "update", "publish", "x"],
        "pip": ["install", "download"],
        "pip3": ["install", "download"],
        "uv": ["add", "sync", "lock", "publish"],
        "docker": ["pull", "push", "login"],
        "brew": ["install", "update", "upgrade", "fetch"],
        "cargo": ["install", "fetch", "publish", "update"],
        "go": ["get", "install"],
        "swift": ["package"]
    ]

    private static let wrappers: Set<String> = [
        "sudo", "doas", "env", "time", "timeout", "nohup", "nice", "caffeinate", "command", "exec", "xargs"
    ]

    private static let commonWords: Set<String> = [
        "swift", "swiftc", "xcodebuild", "xcrun", "clang", "gcc", "make", "cmake", "ninja",
        "node", "deno", "bun", "npx", "bunx", "tsc", "vite", "jest", "vitest", "eslint", "prettier",
        "python", "python3", "pytest", "ruff", "mypy", "rustc", "cargo", "go", "java", "javac",
        "bash", "sh", "zsh", "open", "ps", "kill", "pkill", "lsof", "tar", "zip", "unzip",
        "sqlite3", "ffmpeg", "magick", "osascript", "defaults", "codesign", "sips", "iconutil", "screencapture",
        "claude", "agy", "git", "docker", "pod", "flutter", "dart"
    ]

    private static let knownWords: Set<String> = {
        var s = fileWords
        s.formUnion(neutralWords)
        s.formUnion(netWords)
        s.formUnion(netSubcommands.keys)
        s.formUnion(wrappers)
        s.formUnion(commonWords)
        return s
    }()

    public static func clean(_ text: String, maxLength: Int = 120) -> String {
        let stripped = text.unicodeScalars.map { scalar -> Character in
            if scalar.value < 0x20 || scalar.value == 0x7F || scalar == "\u{2028}" || scalar == "\u{2029}" {
                return " "
            }
            return Character(scalar)
        }
        let collapsed = String(stripped)
            .split(whereSeparator: { $0 == " " || $0 == "\t" })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cut(collapsed, max: maxLength)
    }

    public static func cut(_ text: String, max: Int) -> String {
        guard text.count > max, max > 1 else { return text }
        return String(text.prefix(max - 1)) + "…"
    }

    public static func lastTwo(_ rawPath: String) -> String {
        let normalized = rawPath.replacingOccurrences(of: "\\", with: "/")
        let parts = normalized.split(separator: "/").filter { !$0.isEmpty }
        if parts.isEmpty { return rawPath }
        return parts.suffix(2).joined(separator: "/")
    }

    public static func hostOf(_ rawUrl: String) -> String {
        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), let host = url.host, !host.isEmpty {
            if let port = url.port {
                return cut("\(host):\(port)", max: 40)
            }
            return cut(host, max: 40)
        }
        if let scheme = trimmed.split(separator: ":").first, trimmed.contains(":") {
            return String(scheme)
        }
        return cut(trimmed, max: 32)
    }

    /// Formats Antigravity / Gemini / Claude model IDs into concise labels for the Core circle.
    public static func shortModel(_ raw: String) -> String {
        let model = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if model.isEmpty { return "" }

        // Gemini 4 Neon / Pro / Flash variants: e.g. `gemini-4-neon-high`, `gemini-2.5-pro-preview`
        if model.hasPrefix("gemini-") {
            let trimmed = String(model.dropFirst("gemini-".count))
            let parts = trimmed.split(separator: "-").map(String.init)
            if parts.count >= 2 {
                // `gemini-4-neon-high` -> `neon 4` or `gemini 4 neon`
                let version = parts[0]
                let family = parts[1]
                if family == "neon" || family == "pro" || family == "flash" || family == "ultra" {
                    if parts.count >= 3 && parts[2] == "lite" {
                        return "\(family) \(version) lite"
                    }
                    return "\(family) \(version)"
                }
                return "gemini \(version).\(family)"
            }
            return trimmed
        }

        // Claude models: `claude-opus-4-6` -> `opus 4.6`
        if let range = model.range(of: #"claude-([a-z]+)-(\d+)(?:-(\d+))?"#, options: .regularExpression) {
            let matched = String(model[range])
            let parts = matched.split(separator: "-").map(String.init)
            if parts.count >= 4 {
                return "\(parts[1]) \(parts[2]).\(parts[3])"
            } else if parts.count == 3 {
                return "\(parts[1]) \(parts[2])"
            }
        }

        return cut(raw.replacingOccurrences(of: "models/", with: ""), max: 18)
    }

    public static func formatTokens(_ tokens: Int) -> String {
        let n = max(0, tokens)
        if n < 1000 { return "\(n)" }
        let k = Int((Double(n) / 1000.0).rounded())
        if k < 1000 { return "\(k)k" }
        let m = Double(n) / 1_000_000.0
        if m < 10 {
            return String(format: "%.1fM", m)
        }
        return "\(Int(m.rounded()))M"
    }

    public static func contextWindowTokens(for model: String?, mode: ContextWindowMode) -> Int {
        if mode == .compaction {
            return 200_000
        }
        let lower = (model ?? "").lowercased()
        if lower.contains("claude") { return 200_000 }
        return 1_000_000
    }

    private static func isMemoryPath(_ path: String, setup: MapSetup) -> Bool {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        if normalized.contains("/.claude/projects/") && normalized.contains("/memory/") { return true }
        if normalized.contains("/.gemini/antigravity/knowledge/") { return true }
        return setup.memoryPathList.contains { normalized.localizedCaseInsensitiveContains($0) }
    }

    private static func isSkillPath(_ path: String) -> Bool {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        return normalized.hasSuffix("/SKILL.md") || normalized.contains("/skills/") || normalized.contains("/.agents/skills/")
    }

    private static func skillNameFromPath(_ path: String) -> String {
        let parts = path.replacingOccurrences(of: "\\", with: "/").split(separator: "/").map(String.init)
        if let idx = parts.lastIndex(of: "SKILL.md"), idx > 0 {
            return parts[idx - 1]
        }
        return lastTwo(path)
    }

    /// Classifies an Antigravity (or Claude Code) tool call into a station + safe label.
    public static func classifyTool(
        name rawName: String,
        args: [String: String],
        setup: MapSetup,
        from origin: EntryOrigin = .core
    ) -> ClassifiedAction {
        let t = setup.strings
        let tool = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = tool.lowercased()

        // Helper to grab first non-empty arg from candidate keys
        func arg(_ keys: String...) -> String {
            for k in keys {
                if let v = args[k], !v.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return unquoteArg(v)
                }
            }
            return ""
        }

        // 1. File / Knowledge / Skill read-write tools
        switch lower {
        case "read_file", "view_file", "view_file_outline", "view_code_item",
             "write_file", "write_to_file", "edit_file", "replace_file_content", "multi_replace_file_content",
             "read", "write", "edit", "multiedit", "notebookedit":
            let path = arg("Path", "AbsolutePath", "TargetFile", "file_path", "path")
            if !path.isEmpty {
                if isSkillPath(path) {
                    return ClassifiedAction(station: .skills, label: clean(skillNameFromPath(path)), origin: origin)
                }
                if isMemoryPath(path, setup: setup) {
                    return ClassifiedAction(station: .memory, label: clean(lastTwo(path)), origin: origin)
                }
                return ClassifiedAction(station: .files, label: clean(lastTwo(path)), origin: origin)
            }
            return ClassifiedAction(station: .files, label: tool, origin: origin)

        case "grep_search", "find_by_name", "list_dir", "grep", "glob":
            let display = lower == "grep_search" || lower == "grep" ? "Grep"
                : lower == "find_by_name" || lower == "glob" ? "Glob"
                : "ListDir"
            return ClassifiedAction(station: .files, label: display, origin: origin)

        // 2. Shell / Terminal commands (smart classification: Files vs Network vs Shell!)
        case "run_command", "bash", "powershell", "command_status", "send_command_input", "manage_task":
            let cmd = arg("CommandLine", "command", "cmd")
            let summary = arg("toolSummary", "description", "Action")
            if lower == "manage_task" || lower == "command_status" || lower == "send_command_input" {
                let label = summary.isEmpty ? tool : summary
                return ClassifiedAction(station: .shell, label: clean(label), origin: origin)
            }
            return classifyShellCommand(command: cmd, description: summary, setup: setup, origin: origin)

        // 3. Web / Network / Marketplace
        case "search_web", "websearch", "web_search":
            return ClassifiedAction(station: .web, label: t.webSearch, origin: origin)

        case "read_url_content", "webfetch", "web_fetch":
            let url = arg("Url", "url")
            let label = url.isEmpty ? "fetch" : hostOf(url)
            return ClassifiedAction(station: .web, label: clean(label), origin: origin)

        case "search_marketplace":
            let kind = arg("kind")
            return ClassifiedAction(station: kind == "skill" ? .skills : .web, label: "marketplace", origin: origin)

        case "list_resources", "read_resource":
            let server = arg("ServerName")
            let label = server.isEmpty ? tool : "\(server): resource"
            return ClassifiedAction(station: .web, label: clean(label), origin: origin)

        // 4. Subagents, Swarms, Workflows, Schedules
        case "invoke_subagent", "agent", "task":
            let typeName = arg("TypeName", "subagent_type").lowercased()
            let role = arg("Role", "description")
            if typeName == "browser" {
                return ClassifiedAction(station: .browser, label: clean(role.isEmpty ? "browser agent" : role), origin: origin, isBackgroundCapable: true)
            }
            return ClassifiedAction(station: .agents, label: clean(role.isEmpty ? t.subagent : role), origin: origin, isBackgroundCapable: true)

        case "define_subagent", "manage_subagents", "send_message", "swarm":
            let action = arg("Action", "action", "Name")
            let label = action.isEmpty ? tool : "\(tool): \(action)"
            return ClassifiedAction(station: .agents, label: clean(label), origin: origin)

        case "run_workflow", "workflow":
            let desc = arg("Description")
            return ClassifiedAction(station: .agents, label: clean(desc.isEmpty ? t.workflow : desc), origin: origin, isBackgroundCapable: true)

        case "schedule":
            let cron = arg("CronExpression")
            let dur = arg("DurationSeconds")
            let label = !cron.isEmpty ? "cron \(cron)" : (!dur.isEmpty ? "timer \(dur)s" : "schedule")
            return ClassifiedAction(station: .agents, label: clean(label), origin: origin)

        // 5. User-facing / Planning / Progress
        case "ask_question", "askuserquestion":
            return ClassifiedAction(station: .you, label: t.questionForYou, origin: origin)

        case "update_steps", "update_focus", "task_boundary", "notify_user":
            let focus = arg("focus", "TaskName")
            if !focus.isEmpty {
                return ClassifiedAction(station: .you, label: clean(focus, maxLength: 64), origin: origin)
            }
            return ClassifiedAction(station: .you, label: tool.replacingOccurrences(of: "_", with: " "), origin: origin)

        // 6. Skills & Plugins
        case "skill", "list_plugin_accounts":
            let label = lower == "list_plugin_accounts" ? "plugin accounts" : (arg("skill").isEmpty ? t.skill : arg("skill"))
            return ClassifiedAction(station: .skills, label: clean(label), origin: origin)

        // 7. Browser tools
        case let s where s.hasPrefix("browser_") || s.contains("chrome_devtools"):
            let url = arg("url", "Url")
            let label = !url.isEmpty ? hostOf(url) : s.replacingOccurrences(of: "browser_", with: "").replacingOccurrences(of: "_", with: " ")
            return ClassifiedAction(station: .browser, label: clean(label), origin: origin)

        default:
            break
        }

        // 8. MCP tools (`mcp_<server>_<tool>` or `mcp__<server>__<tool>`)
        if lower.hasPrefix("mcp_") {
            let trimmed = String(tool.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            let parts = trimmed.split(separator: "_", maxSplits: 1).map(String.init)
            let server = parts.first ?? "mcp"
            let action = (parts.count > 1 ? parts[1] : trimmed).replacingOccurrences(of: "_", with: " ")
            if setup.memoryServerSet.contains(server.lowercased()) || server.lowercased().contains("memory") {
                return ClassifiedAction(station: .memory, label: clean(action), origin: origin)
            }
            if server.lowercased().contains("browser") || server.lowercased().contains("chrome") {
                let url = arg("url", "Url")
                return ClassifiedAction(station: .browser, label: clean(url.isEmpty ? action : hostOf(url)), origin: origin)
            }
            return ClassifiedAction(station: .web, label: clean("\(server): \(action)"), origin: origin)
        }

        // Fallback
        return ClassifiedAction(station: .shell, label: clean(tool.replacingOccurrences(of: "_", with: " ")), origin: origin)
    }

    /// Analyzes a shell command line into Files, Network, or Shell with privacy-safe labels.
    public static func classifyShellCommand(
        command rawCommand: String,
        description: String,
        setup: MapSetup,
        origin: EntryOrigin
    ) -> ClassifiedAction {
        let prefix = String(rawCommand.prefix(8000))
        let segments = prefix
            .replacingOccurrences(of: "&&", with: ";")
            .replacingOccurrences(of: "||", with: ";")
            .replacingOccurrences(of: "|", with: ";")
            .replacingOccurrences(of: "\n", with: ";")
            .split(separator: ";")

        var sawFile = false
        var sawNet = false
        var sawOther = false
        var firstKnownCmd: String?

        for seg in segments {
            let tokens = seg.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            var idx = 0
            // Skip env assignments & wrappers
            while idx < tokens.count {
                let w = tokens[idx]
                if w.contains("=") && !w.hasPrefix("-") && !w.hasPrefix("/") {
                    idx += 1
                    continue
                }
                let base = baseCommandName(w)
                if wrappers.contains(base) {
                    idx += 1
                    continue
                }
                break
            }
            guard idx < tokens.count else { continue }
            let cmd = baseCommandName(tokens[idx])
            if cmd.isEmpty { continue }

            if firstKnownCmd == nil && knownWords.contains(cmd) {
                firstKnownCmd = cmd
            }

            if netWords.contains(cmd) {
                sawNet = true
            } else if let subSet = netSubcommands[cmd] {
                let rest = tokens.dropFirst(idx + 1).first(where: { !$0.hasPrefix("-") })?.lowercased() ?? ""
                if subSet.contains(rest) {
                    sawNet = true
                } else {
                    sawOther = true
                }
            } else if fileWords.contains(cmd) {
                sawFile = true
            } else if neutralWords.contains(cmd) {
                continue
            } else {
                sawOther = true
            }
        }

        let station: StationId
        if sawNet {
            station = .web
        } else if sawFile && !sawOther {
            station = .files
        } else {
            station = .shell
        }

        let label: String
        let cleanedDesc = clean(description)
        if !cleanedDesc.isEmpty {
            label = cleanedDesc
        } else if let known = firstKnownCmd {
            label = known
        } else {
            label = "shell"
        }

        return ClassifiedAction(station: station, label: label, origin: origin, isBackgroundCapable: true)
    }

    private static func baseCommandName(_ token: String) -> String {
        let unq = token.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        let last = unq.split(separator: "/").last.map(String.init) ?? unq
        return last.lowercased().replacingOccurrences(of: ".exe", with: "")
    }

    private static func unquoteArg(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count >= 2 && s.hasPrefix("\"") && s.hasSuffix("\"") {
            s = String(s.dropFirst().dropLast())
            s = s.replacingOccurrences(of: "\\\"", with: "\"")
                 .replacingOccurrences(of: "\\n", with: "\n")
                 .replacingOccurrences(of: "\\\\", with: "\\")
        }
        return s
    }
}

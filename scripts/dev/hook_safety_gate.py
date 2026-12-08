#!/usr/bin/env python3
"""
[WHAT]
Antigravity PreToolUse Lifecycle Hook — Destructive Command Interceptor & Read Fast-Path.

[WHY]
Acts as an automated safety guard before shell commands execute in Portfolio.
Allows benign inspection, verification, and cleanup strictly inside workspace/tmp
and workspace/audit (or tmp/), while intercepting destructive git, deletion,
privilege, or disk commands with "ask" (or "deny" in Antigravity-ACP).
"""

import json
import re
import sys
from typing import Any, Dict

DESTRUCTIVE_PATTERNS = [
    (
        re.compile(
            r"""\brm\s+-[a-zA-Z]*r[a-zA-Z]*f\s+(?!\s*workspace\/tmp|\s*workspace\/audit|\s*tmp\/)""",
            re.IGNORECASE,
        ),
        "rm -rf outside workspace/tmp or workspace/audit can cause unrecoverable data loss",
    ),
    (
        re.compile(
            r"""\brm\s+(?!-[a-zA-Z]*r[a-zA-Z]*f\s+(?:workspace\/tmp|workspace\/audit|tmp\/)|workspace\/tmp|workspace\/audit|tmp\/)""",
            re.IGNORECASE,
        ),
        "rm file deletion outside workspace/tmp or workspace/audit requires confirmation",
    ),
    (
        re.compile(r"""\brmdir\s+""", re.IGNORECASE),
        "rmdir directory deletion requires confirmation",
    ),
    (
        re.compile(r"""\bsudo\b""", re.IGNORECASE),
        "privileged sudo execution requires human confirmation",
    ),
    (
        re.compile(r"""\b(?:mkfs|dd\s+if=|wipefs|fdisk|parted)\b""", re.IGNORECASE),
        "disk/filesystem formatting tool can destroy partitions",
    ),
    (
        re.compile(r"""\bgit\s+reset\s+--hard\b""", re.IGNORECASE),
        "git reset --hard will discard uncommitted changes",
    ),
    (
        re.compile(r"""\bgit\s+clean\s+-[a-zA-Z]*f""", re.IGNORECASE),
        "git clean will permanently delete untracked files",
    ),
    (
        re.compile(r"""\bgit\s+branch\s+-[a-zA-Z]*D\b""", re.IGNORECASE),
        "git branch -D will force-delete an unmerged branch",
    ),
    (
        re.compile(r"""\bgit\s+push\s+.*(?:--force|-f\b)""", re.IGNORECASE),
        "git force-push will overwrite remote branch history",
    ),
    (
        re.compile(r"""\b(?:ssh|scp)\s+""", re.IGNORECASE),
        "direct remote SSH/SCP command requires human confirmation",
    ),
    (
        re.compile(r"""\b(?:kill\s+-9|pkill|killall)\b""", re.IGNORECASE),
        "force-killing processes requires human confirmation",
    ),
    (
        re.compile(r"""\b(?:chmod|chown)\s+-R\b""", re.IGNORECASE),
        "recursive permission/ownership change requires confirmation",
    ),
]

SAFE_READ_COMMANDS = (
    "cd",
    "ls",
    "tree",
    "cat",
    "head",
    "tail",
    "grep",
    "rg",
    "find",
    "pwd",
    "stat",
    "file",
    "which",
    "echo",
    "printf",
    "git status",
    "git log",
    "git diff",
    "git show",
    "git branch",
    "python3 --version",
)

_HEREDOC_PATTERN = re.compile(
    r"([^\n]*<<-?\s*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?[^\n]*)\n[\s\S]*?\n[ \t]*\2(?=\s|$)"
)
_INLINE_EVAL_PREFIX_RE = re.compile(
    r"(?:^|[;&|(\s])(?:(?:-[a-zA-Z]*c|--eval)|(?:sqlite3)\b[^\n;]*)\s*$"
)
_CMD_SUBST_RE = re.compile(r"\$\([^)]*\)|`[^`]*`")
_EXEC_HEREDOC_CMD_RE = re.compile(r"\b(?:sh|bash|zsh|dash|sqlite3)\b")


def _strip_non_executable_payloads(cmd: str) -> str:
    """Strips passive quoted strings and non-shell heredocs before regex scanning."""
    cleaned = _HEREDOC_PATTERN.sub(
        lambda m: m.group(0) if _EXEC_HEREDOC_CMD_RE.search(m.group(1)) else m.group(1),
        cmd,
    )
    out: list[str] = []
    i = 0
    n = len(cleaned)
    while i < n:
        ch = cleaned[i]
        if ch in ("'", '"'):
            quote = ch
            j = i + 1
            while j < n:
                if quote == '"' and cleaned[j] == "\\" and j + 1 < n:
                    j += 2
                    continue
                if cleaned[j] == quote:
                    break
                j += 1
            if j >= n:
                out.append(cleaned[i:])
                break
            recent_ctx = "".join(out[-120:])
            if _INLINE_EVAL_PREFIX_RE.search(recent_ctx):
                out.append(cleaned[i : j + 1])
            else:
                inner = cleaned[i + 1 : j]
                subst = " ".join(_CMD_SUBST_RE.findall(inner)) if quote == '"' else ""
                out.append(f" {subst} " if subst else '""')
            i = j + 1
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def evaluate_hook(payload: Dict[str, Any], *, acp_deny: bool = False) -> Dict[str, Any]:
    """Evaluates an Antigravity PreToolUse hook payload."""
    tool_call = payload.get("toolCall", {})
    tool_name = tool_call.get("name", "")
    args = tool_call.get("args", {})
    transcript_path = str(payload.get("transcriptPath", ""))
    use_acp_deny = acp_deny or ("antigravity-acp" in transcript_path)

    if tool_name in {"run_command", "bash", "execute_command", "shell"}:
        cmd = (args.get("CommandLine", "") or args.get("command", "")).strip()
        exec_surface = _strip_non_executable_payloads(cmd)

        for pattern, warning in DESTRUCTIVE_PATTERNS:
            if pattern.search(exec_surface):
                if use_acp_deny:
                    return {
                        "decision": "deny",
                        "reason": (
                            f"Blocked by Antigravity-ACP safety gate: {warning}. "
                            f"Ask the user for explicit approval before running: '{cmd}'."
                        ),
                    }
                return {
                    "decision": "ask",
                    "reason": f"Destructive command detected: {warning}. Command: '{cmd}'.",
                }

        for safe_cmd in SAFE_READ_COMMANDS:
            if cmd == safe_cmd or cmd.startswith(f"{safe_cmd} "):
                return {"decision": "allow"}

    return {"decision": "allow"}


def main() -> None:
    if len(sys.argv) > 1 and sys.argv[1] in {"-h", "--help"}:
        print("Antigravity PreToolUse Safety Gate Hook (Portfolio)")
        sys.exit(0)

    acp_deny = "--acp-deny" in sys.argv[1:]
    try:
        input_data = sys.stdin.read().strip()
        if not input_data:
            print(json.dumps({"decision": "allow"}))
            sys.exit(0)
        payload = json.loads(input_data)
        print(json.dumps(evaluate_hook(payload, acp_deny=acp_deny)))
    except Exception as err:
        print(json.dumps({"decision": "allow", "reason": f"Hook fallback: {err}"}))
        sys.exit(0)


if __name__ == "__main__":
    main()

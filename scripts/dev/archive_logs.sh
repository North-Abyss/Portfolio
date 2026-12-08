#!/usr/bin/env bash

# ==============================================================================
# PT Log & Cache Archiver (scripts/dev/archive_logs.sh)
# Rotates older entries from log.md into docs/logs/YYYY-MM.md and optionally
# cleans stale test/MCP logs and caches.
# Usage: ./scripts/dev/archive_logs.sh [--root <dir>] [--keep <N>] [--clean-tmp]
# ==============================================================================

set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KEEP_COUNT=5
CLEAN_TMP=false

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --root) ROOT_DIR="$(cd "$2" && pwd)"; shift 2 ;;
        --keep) KEEP_COUNT="$2"; shift 2 ;;
        --clean-tmp) CLEAN_TMP=true; shift ;;
        -h|--help)
            echo "Usage: ./scripts/dev/archive_logs.sh [--root <dir>] [--keep <N>] [--clean-tmp]"
            exit 0
            ;;
        *) echo "Unknown argument: $1"; exit 1 ;;
    esac
done

python3 - "$ROOT_DIR" "$KEEP_COUNT" <<'EOF'
import os
import re
import sys

root_dir = sys.argv[1]
keep_n = max(1, int(sys.argv[2]))
log_path = os.path.join(root_dir, "log.md")
if not os.path.isfile(log_path):
    sys.exit(0)

with open(log_path, "r", encoding="utf-8") as fh:
    text = fh.read()

pattern = re.compile(r"(?=^##\s+\[(\d{4}-\d{2})[^\]]*\])", re.MULTILINE)
parts = pattern.split(text)
if len(parts) <= 1:
    sys.exit(0)

header = parts[0]
entries = []
for i in range(1, len(parts), 2):
    ym = parts[i]
    body = parts[i + 1]
    entries.append((ym, body))

if len(entries) <= keep_n:
    print(f"log.md has {len(entries)} entries (<= {keep_n}); nothing to archive.")
    sys.exit(0)

to_archive = entries[:-keep_n]
to_keep = entries[-keep_n:]

logs_dir = os.path.join(root_dir, "docs/logs")
os.makedirs(logs_dir, exist_ok=True)

grouped = {}
for ym, body in to_archive:
    grouped.setdefault(ym, []).append(body.strip())

for ym, blocks in sorted(grouped.items()):
    dest = os.path.join(logs_dir, f"{ym}.md")
    prefix = "" if os.path.isfile(dest) else f"# Engineering Log Archive — {ym}\n\n"
    with open(dest, "a", encoding="utf-8") as fh:
        if prefix:
            fh.write(prefix)
        fh.write("\n\n".join(blocks) + "\n\n")
    print(f"Archived {len(blocks)} entry(s) -> docs/logs/{ym}.md")

new_log = header.rstrip() + "\n\n" + "\n\n".join(body.strip() for _, body in to_keep) + "\n"
with open(log_path, "w", encoding="utf-8") as fh:
    fh.write(new_log)
print(f"Kept {len(to_keep)} recent entry(s) in log.md.")
EOF

if [[ "$CLEAN_TMP" == true ]]; then
    find "$ROOT_DIR" -type d \( -name "__pycache__" -o -name ".pytest_cache" \) -exec rm -rf {} + 2>/dev/null || true
    rm -f "$ROOT_DIR"/workspace/tmp/*.log "$ROOT_DIR"/workspace/audit/*.log 2>/dev/null || true
    rm -rf "$ROOT_DIR/.playwright-mcp" "$ROOT_DIR/.agents/skills/system" 2>/dev/null || true
    echo "✔ Cleaned test logs, MCP traces, and Python caches."
fi

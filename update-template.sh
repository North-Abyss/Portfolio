#!/usr/bin/env bash

# ==============================================================================
# Universal Project Template Updater (update-template.sh)
# Downstream-controlled selective sync: each project pulls ONLY the modules
# matching its `.pt-profile` (showcase | app | full) or explicit `--only` list.
# ==============================================================================

set -e

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m'

UPSTREAM_REPO="https://github.com/North-Abyss/PT.git"
TARGET_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCAL_FALLBACK="${PT_TEMPLATE_DIR:-$(cd "${TARGET_DIR}/.." && pwd)/PT}"

CHECK_ONLY=false
DRY_RUN=false
FORCE=false
OVERWRITE_RUNNERS=false
LIST_ONLY=false
CUSTOM_SOURCE=""
PROFILE=""
ONLY_MODULES=""

show_help() {
    echo -e "${BOLD}Universal Template Updater (update-template.sh)${NC}"
    echo ""
    echo "Usage: ./update-template.sh [options]"
    echo ""
    echo "Options:"
    echo "  --list                List selectable profiles and modules"
    echo "  --profile <name>      Override .pt-profile (showcase | app | full)"
    echo "  --only <m1,m2>        Sync only named modules (core,pages,docker,desktop,team,zed,docs)"
    echo "  --check               Check for upstream updates without applying changes"
    echo "  --dry-run             Preview file diffs without writing"
    echo "  --force               Apply upstream updates to selected files"
    echo "  --overwrite-runners   Force overwrite protected runners (run.sh, git-sync.sh)"
    echo "  --source <path>       Override source (local directory or git URL)"
    echo "  -h, --help            Show this help dialog"
    exit 0
}

list_modules() {
    echo -e "${BOLD}PT Selectable Profiles & Modules:${NC}"
    echo ""
    echo "Profiles (.pt-profile):"
    echo "  showcase   Frontend-only / static sites (modules: core,pages)"
    echo "  app        Full-stack / mobile apps     (modules: core,pages,docker,zed)"
    echo "  full       Enterprise / team / desktop  (modules: core,pages,docker,desktop,team,zed,docs)"
    echo ""
    echo "Modules (--only <m1,m2>):"
    echo "  core       AGENTS.md, hooks, auditors, archive_logs.sh, apply_profile.sh"
    echo "  pages      GitHub Pages deploy script & workflow (config/ci/pages.yml)"
    echo "  docker     Docker Compose & Dockerfile templates (config/docker/*)"
    echo "  desktop    Tauri v2 packaging harness (config/packaging/desktop/*)"
    echo "  team       Team TUI/CLI (scripts/dev/team*), CODEOWNERS, bounty templates"
    echo "  zed        Zed/OpenCode/MCP configs (.zed/*, config/mcp/*, setup_mcp.sh)"
    echo "  docs       Onboarding & workflow guides (docs/guides/*, APP_SPEC.md.template)"
    exit 0
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --list) LIST_ONLY=true; shift ;;
        --profile) PROFILE="$2"; shift 2 ;;
        --only) ONLY_MODULES="$2"; shift 2 ;;
        --check) CHECK_ONLY=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --force) FORCE=true; shift ;;
        --overwrite-runners) OVERWRITE_RUNNERS=true; shift ;;
        --source) CUSTOM_SOURCE="$2"; shift 2 ;;
        -h|--help) show_help ;;
        *) echo -e "${RED}Unknown argument: $1${NC}"; exit 1 ;;
    esac
done

[[ "$LIST_ONLY" == true ]] && list_modules

# Resolve active profile from flag or .pt-profile
if [[ -z "$PROFILE" && -f "$TARGET_DIR/.pt-profile" ]]; then
    PROFILE="$(tr -d '[:space:]' < "$TARGET_DIR/.pt-profile" | tr '[:upper:]' '[:lower:]')"
fi
PROFILE="${PROFILE:-full}"

if [[ -z "$ONLY_MODULES" ]]; then
    case "$PROFILE" in
        showcase) ONLY_MODULES="core,pages" ;;
        app) ONLY_MODULES="core,pages,docker,zed" ;;
        full) ONLY_MODULES="core,pages,docker,desktop,team,zed,docs" ;;
        *) echo -e "${RED}Unknown profile: $PROFILE (expected showcase|app|full)${NC}"; exit 1 ;;
    esac
fi

has_mod() { [[ ",${ONLY_MODULES}," == *",$1,"* ]]; }

echo -e "${BOLD}${BLUE}================================================================${NC}"
echo -e "${BOLD}${BLUE}    🔄 PT Selective Sync (profile: ${PROFILE} | modules: ${ONLY_MODULES})${NC}"
echo -e "${BOLD}${BLUE}================================================================${NC}\n"

TMP_DIR=""
SOURCE_DIR=""
if [[ -n "$CUSTOM_SOURCE" ]]; then
    if [[ -d "$CUSTOM_SOURCE" ]]; then
        SOURCE_DIR="$CUSTOM_SOURCE"
    else
        TMP_DIR="$(mktemp -d /tmp/pt-sync-XXXXXX)"
        git clone --depth 1 "$CUSTOM_SOURCE" "$TMP_DIR" >/dev/null 2>&1
        SOURCE_DIR="$TMP_DIR"
    fi
elif [[ "$TARGET_DIR" != "$LOCAL_FALLBACK" && -d "$LOCAL_FALLBACK" ]]; then
    SOURCE_DIR="$LOCAL_FALLBACK"
else
    TMP_DIR="$(mktemp -d /tmp/pt-sync-XXXXXX)"
    if command -v gh >/dev/null 2>&1; then
        gh repo clone North-Abyss/PT "$TMP_DIR" -- --depth 1 >/dev/null 2>&1 || git clone --depth 1 "$UPSTREAM_REPO" "$TMP_DIR" >/dev/null 2>&1
    else
        git clone --depth 1 "$UPSTREAM_REPO" "$TMP_DIR" >/dev/null 2>&1
    fi
    SOURCE_DIR="$TMP_DIR"
fi

cleanup() { [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]] && rm -rf "$TMP_DIR"; }
trap cleanup EXIT

if [[ "$TARGET_DIR" == "$SOURCE_DIR" ]]; then
    echo -e "${YELLOW}Notice: Current directory is already the master template root ($TARGET_DIR).${NC}"
    exit 0
fi

PROTECTED_FILES=("run.sh" "git-sync.sh")
MANAGED_FILES=("update-template.sh")
MANAGED_DIRS=()

if has_mod "core"; then
    MANAGED_FILES+=(
        "docs/specs/template.md"
        "scripts/README.md"
        "scripts/dev/verify_template.py"
        "scripts/dev/verify_code_rules.py"
        "scripts/dev/verify_web.sh"
        "scripts/dev/hook_safety_gate.py"
        "scripts/dev/apply_profile.sh"
        "scripts/dev/archive_logs.sh"
        ".agents/hooks.json"
        ".cursorignore"
        ".agentignore"
        ".githooks/pre-commit"
    )
    MANAGED_DIRS+=(".agents/skills/spec-planner" ".agents/skills/tdd-implementer" ".agents/skills/browser-testing")
fi
if has_mod "pages"; then
    MANAGED_FILES+=("scripts/deployment/deploy_gh_pages.sh" "config/ci/pages.yml")
fi
if has_mod "docker"; then
    MANAGED_FILES+=("scripts/dev/verify_env.py" "config/docker/.dockerignore.template")
    MANAGED_DIRS+=("config/docker")
    MANAGED_DIRS+=(".agents/skills/circuit-breaker" ".agents/skills/code-review" ".agents/skills/template-sync" ".agents/skills/doc-governance" ".agents/skills/security-auditor")
fi
if has_mod "desktop"; then
    MANAGED_FILES+=("scripts/deployment/deploy_server.sh" "config/ci/deploy-server.yml" "config/ci/desktop-release.yml")
    MANAGED_DIRS+=("config/packaging/desktop" ".agents/skills/deploy-orchestrator" ".agents/skills/db-migrator" ".agents/skills/agent-architect")
fi
if has_mod "team"; then
    MANAGED_FILES+=(
        "scripts/dev/team.sh"
        "scripts/dev/team_ui.py"
        ".github/CODEOWNERS.template"
        ".github/ISSUE_TEMPLATE/bounty_task.md"
        ".github/PULL_REQUEST_TEMPLATE.md"
        "config/ci/bounty-pr-sync.yml"
    )
fi
if has_mod "zed"; then
    MANAGED_FILES+=(
        "scripts/dev/setup_mcp.sh"
        "config/mcp/mcp_config.template.json"
        "config/mcp/zed_settings.template.json"
        "config/mcp/zed_user_preferences.template.json"
        "config/mcp/zed_tasks.template.json"
        "config/mcp/zed_antigravity_theme.template.json"
        "config/mcp/antigravity_hooks.template.json"
        "config/mcp/opencode.template.jsonc"
        ".zed/settings.json"
        ".zed/tasks.json"
    )
    MANAGED_DIRS+=("config/mcp/opencode_agents" ".agents/skills/mcp-tooling")
fi
if has_mod "docs"; then
    MANAGED_FILES+=("docs/APP_SPEC.md.template" "docs/guides/TEAM_WORKFLOW.md" "docs/guides/LEARNING_GIT_JIRA_AND_TEAM.md")
fi

CHANGES_DETECTED=0
for file in "${PROTECTED_FILES[@]}"; do
    src_file="$SOURCE_DIR/$file"
    dst_file="$TARGET_DIR/$file"
    if [[ -f "$src_file" ]] && { [[ ! -f "$dst_file" ]] || ! cmp -s "$src_file" "$dst_file"; }; then
        if [[ "$OVERWRITE_RUNNERS" == true ]]; then
            echo -e "  ${YELLOW}* Protected runner update pending:${NC} $file"
            CHANGES_DETECTED=$((CHANGES_DETECTED + 1))
        else
            echo -e "  ${BLUE}ℹ Protected runner preserved:${NC} $file"
        fi
    fi
done

for file in "${MANAGED_FILES[@]}"; do
    src_file="$SOURCE_DIR/$file"
    dst_file="$TARGET_DIR/$file"
    if [[ -f "$src_file" ]] && { [[ ! -f "$dst_file" ]] || ! cmp -s "$src_file" "$dst_file"; }; then
        echo -e "  ${YELLOW}* Update available:${NC} $file"
        CHANGES_DETECTED=$((CHANGES_DETECTED + 1))
        [[ "$DRY_RUN" == true && -f "$dst_file" ]] && diff -u "$dst_file" "$src_file" || true
    fi
done

for dir in "${MANAGED_DIRS[@]}"; do
    src_dir="$SOURCE_DIR/$dir"
    dst_dir="$TARGET_DIR/$dir"
    if [[ -d "$src_dir" ]]; then
        while IFS= read -r -d '' src_path; do
            rel_path="${src_path#$src_dir/}"
            dst_path="$dst_dir/$rel_path"
            if [[ ! -f "$dst_path" ]] || ! cmp -s "$src_path" "$dst_path"; then
                echo -e "  ${YELLOW}* Asset update:${NC} $dir/$rel_path"
                CHANGES_DETECTED=$((CHANGES_DETECTED + 1))
            fi
        done < <(find "$src_dir" -type f -print0)
    fi
done

if [[ "$CHANGES_DETECTED" -eq 0 ]]; then
    echo -e "\n${GREEN}✓ Project ($PROFILE) is already up to date!${NC}"
    exit 0
fi

echo -e "\n${BOLD}Total updates detected: ${CHANGES_DETECTED}${NC}"
[[ "$CHECK_ONLY" == true || "$DRY_RUN" == true ]] && exit 0

if [[ "$FORCE" != true ]]; then
    read -r -p "Apply selected upstream updates ($ONLY_MODULES)? (y/n) [y]: " confirm
    [[ "${confirm,,}" =~ ^(n|no)$ ]] && exit 0
fi

if [[ "$OVERWRITE_RUNNERS" == true ]]; then
    for file in "${PROTECTED_FILES[@]}"; do
        [[ -f "$SOURCE_DIR/$file" ]] && cp "$SOURCE_DIR/$file" "$TARGET_DIR/$file"
    done
fi
for file in "${MANAGED_FILES[@]}"; do
    if [[ -f "$SOURCE_DIR/$file" ]]; then
        mkdir -p "$(dirname "$TARGET_DIR/$file")"
        cp "$SOURCE_DIR/$file" "$TARGET_DIR/$file"
        echo -e "  ${GREEN}✓ Updated:${NC} $file"
    fi
done
for dir in "${MANAGED_DIRS[@]}"; do
    if [[ -d "$SOURCE_DIR/$dir" ]]; then
        mkdir -p "$TARGET_DIR/$dir"
        cp -r "$SOURCE_DIR/$dir/"* "$TARGET_DIR/$dir/"
        echo -e "  ${GREEN}✓ Synced:${NC} $dir"
    fi
done

chmod +x "$TARGET_DIR"/git-sync.sh "$TARGET_DIR"/run.sh "$TARGET_DIR"/update-template.sh 2>/dev/null || true
find "$TARGET_DIR/scripts" -type f \( -name "*.sh" -o -name "*.py" \) -exec chmod +x {} + 2>/dev/null || true
echo -e "\n${GREEN}✓ Selective sync complete (${PROFILE}).${NC}"

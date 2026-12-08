#!/usr/bin/env bash

# ==============================================================================
# PT Project Profile Pruner (scripts/dev/apply_profile.sh)
# Trims unused layers, templates, and skills to match showcase or app profiles.
# Safe by default (--dry-run); pass --apply to actually prune target paths.
# Usage: ./scripts/dev/apply_profile.sh --profile showcase [--dry-run | --apply]
# ==============================================================================

set -e

YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

PROFILE="showcase"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APPLY=false

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --profile) PROFILE="$2"; shift 2 ;;
        --root) ROOT_DIR="$(cd "$2" && pwd)"; shift 2 ;;
        --apply) APPLY=true; shift ;;
        --dry-run) APPLY=false; shift ;;
        -h|--help)
            echo "Usage: ./scripts/dev/apply_profile.sh --profile <showcase|app|full> [--root <dir>] [--dry-run | --apply]"
            exit 0
            ;;
        *) echo -e "${RED}Unknown argument: $1${NC}"; exit 1 ;;
    esac
done

SHOWCASE_PRUNE=(
    "src/backend"
    "src/database"
    "src/integrations"
    "src/shared"
    "config/packaging"
    "config/docker"
    "config/mcp"
    "config/environments"
    "config/ci/deploy-server.yml"
    "config/ci/desktop-release.yml"
    "config/ci/bounty-pr-sync.yml"
    "scripts/deployment/deploy_server.sh"
    "scripts/dev/team.sh"
    "scripts/dev/team_ui.py"
    "scripts/dev/verify_env.py"
    "scripts/dev/setup_mcp.sh"
    ".github/CODEOWNERS.template"
    ".github/ISSUE_TEMPLATE/bounty_task.md"
    ".agents/skills/db-migrator"
    ".agents/skills/deploy-orchestrator"
    ".agents/skills/agent-architect"
    ".agents/skills/mcp-tooling"
    ".agents/skills/security-auditor"
    ".agents/skills/doc-governance"
    ".agents/skills/code-review"
    ".agents/skills/circuit-breaker"
    ".agents/skills/template-sync"
    "docs/guides/TEAM_WORKFLOW.md"
    "docs/guides/LEARNING_GIT_JIRA_AND_TEAM.md"
    "docs/guides/Guide-ZED.md"
    "docs/guides/zed_portable_configs.md"
    "docs/guides/model_benchmarks_and_routing.md"
    "docs/APP_SPEC.md.template"
)

APP_PRUNE=(
    "config/packaging"
    "scripts/deployment/deploy_server.sh"
    "scripts/dev/team.sh"
    "scripts/dev/team_ui.py"
    "config/ci/desktop-release.yml"
    "config/ci/bounty-pr-sync.yml"
    ".github/CODEOWNERS.template"
    ".github/ISSUE_TEMPLATE/bounty_task.md"
    ".agents/skills/deploy-orchestrator"
    ".agents/skills/agent-architect"
    ".agents/skills/db-migrator"
    ".agents/skills/mcp-tooling"
)

TARGETS=()
case "$PROFILE" in
    showcase) TARGETS=("${SHOWCASE_PRUNE[@]}") ;;
    app) TARGETS=("${APP_PRUNE[@]}") ;;
    full) TARGETS=() ;;
    *) echo -e "${RED}Invalid profile: $PROFILE (expected showcase|app|full)${NC}"; exit 1 ;;
esac

echo -e "${BLUE}Applying PT profile '${PROFILE}' on ${ROOT_DIR}...${NC}"
for rel in "${TARGETS[@]}"; do
    full="$ROOT_DIR/$rel"
    if [[ -e "$full" ]]; then
        if [[ "$APPLY" == true ]]; then
            rm -rf "$full"
            echo -e "  ${GREEN}✓ Pruned:${NC} $rel"
        else
            echo -e "  ${YELLOW}[DRY RUN]${NC} Would prune: $rel"
        fi
    fi
done

if [[ "$APPLY" == true ]]; then
    echo "$PROFILE" > "$ROOT_DIR/.pt-profile"
    echo -e "${GREEN}✔ Profile '$PROFILE' recorded in .pt-profile.${NC}"
else
    echo -e "${YELLOW}Preview complete. Pass --apply to execute pruning.${NC}"
fi

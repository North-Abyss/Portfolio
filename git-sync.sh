#!/usr/bin/env bash

# ==============================================================================
# Git Commit & Sync Script (Universal v0.6.0)
# Syncs local repository with remote and optionally triggers Cloud CI/CD & Deploys
# Usage: ./git-sync.sh [options]
# Options:
#   --sync                  Non-interactive mode (commit & push only, skip CI prompts)
#   -m, --message "msg"     Commit message (auto-timestamps if left blank)
#   -b, --branch "branch"   Target branch (defaults to current branch)
#   -t, --tag "tag"         Release tag to push (e.g., v1.0.0)
#   -d, --deploy            Fast-path: empty commit + push to trigger deploy pipeline
#   -f, --force-deploy      Deploy without confirmation prompt
#   --deploy-web            Trigger Web Deploy pipeline
#   -h, --help              Show help message
#   -v, --version           Show script version
# ==============================================================================

set -e

# Output Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

VERSION="v0.6.0"
SYNC_ONLY=false
COMMIT_MSG=""
TARGET_BRANCH=""
RELEASE_TAG=""
DEPLOY_WEB=""
DEPLOY_FAST=false
FORCE_DEPLOY=false
SKIP_CI=false
WATCH_CI=false

# Parse Command-Line Arguments
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --sync)
            SYNC_ONLY=true
            shift
            ;;
        -m|--message)
            if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then
                COMMIT_MSG="$2"
                shift 2
            else
                echo -e "${RED}Error: -m/--message requires a value.${NC}"
                exit 1
            fi
            ;;
        -b|--branch)
            if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then
                TARGET_BRANCH="$2"
                shift 2
            else
                echo -e "${RED}Error: -b/--branch requires a value.${NC}"
                exit 1
            fi
            ;;
        -t|--tag)
            if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then
                RELEASE_TAG="$2"
                shift 2
            else
                echo -e "${RED}Error: -t/--tag requires a value.${NC}"
                exit 1
            fi
            ;;
        -d|--deploy)
            DEPLOY_FAST=true
            shift
            ;;
        -f|--force-deploy)
            DEPLOY_FAST=true
            FORCE_DEPLOY=true
            shift
            ;;
        --deploy-web)
            DEPLOY_WEB="y"
            shift
            ;;
        --skip-ci)
            SKIP_CI=true
            shift
            ;;
        --watch)
            WATCH_CI=true
            shift
            ;;
        -v|--version)
            echo -e "git-sync.sh ${VERSION}"
            exit 0
            ;;
        -h|--help|-help|-\?)
            echo -e "${BOLD}Usage:${NC} ./git-sync.sh [options]"
            echo ""
            echo "Options:"
            echo "  --sync                Skip interactive prompts (git commit & push only)"
            echo "  -m, --message <msg>   Commit message (defaults to timestamp if blank)"
            echo "  -b, --branch <branch> Target branch (defaults to current active branch)"
            echo "  -t, --tag <tag>       Create and push a release tag (e.g. v1.0.0)"
            echo "  -d, --deploy          Fast-path: empty commit + push to trigger deploy pipeline"
            echo "  -f, --force-deploy    Deploy without confirmation prompt"
            echo "  --deploy-web          Trigger automated web deployment tag"
            echo "  --skip-ci             Append [skip ci] to avoid triggering cloud CI builds"
            echo "  --watch               Watch streaming CI logs via gh CLI after push"
            echo "  -v, --version         Display script version"
            echo "  -h, --help            Display this help dialog"
            exit 0
            ;;
        *)
            echo -e "${RED}Error: Unknown parameter passed: $1${NC}"
            echo -e "Run ${YELLOW}./git-sync.sh --help${NC} for available options."
            exit 1
            ;;
    esac
done

# Ensure we are inside a Git repository
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo -e "${RED}Error: Not inside a Git repository. Run 'git init' first.${NC}"
    exit 1
fi

echo -e "${BLUE}=== Starting Repository Sync (${VERSION}) ===${NC}"

# 1. Branch Resolution
current_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "main")

if [[ -z "$TARGET_BRANCH" ]]; then
    if [[ "$SYNC_ONLY" == true ]]; then
        TARGET_BRANCH="$current_branch"
    else
        echo -e "${YELLOW}Available local branches:${NC}"
        git branch --format="  %(refname:short)" 2>/dev/null || echo "  $current_branch"
        echo ""
        echo -e "${YELLOW}Remote tracking branches:${NC}"
        git branch -r --format="  %(refname:short)" 2>/dev/null | head -15 || true
        echo ""
        read -r -p "Target branch [$current_branch]: " user_branch
        TARGET_BRANCH=${user_branch:-$current_branch}
    fi
fi

if [[ "$current_branch" != "$TARGET_BRANCH" ]]; then
    echo -e "${YELLOW}Switching to branch '$TARGET_BRANCH'...${NC}"
    git checkout "$TARGET_BRANCH" 2>/dev/null || git checkout -b "$TARGET_BRANCH"
fi

# 2. Stage and Commit Changes
echo -e "${BLUE}Staging modified files...${NC}"
git add .

if [[ -n "$(git status --porcelain)" ]]; then
    if [[ -z "$COMMIT_MSG" ]]; then
        if [[ "$SYNC_ONLY" == true ]]; then
            COMMIT_MSG="sync: automated update $(date '+%d-%b-%Y %H:%M')"
        else
            read -r -p "Enter commit message (leave blank for auto-timestamp): " user_msg
            COMMIT_MSG=${user_msg:-"$(date '+%d-%b-%Y-T-%H:%M')"}
        fi
    fi

    if [[ "$SKIP_CI" == true && "$COMMIT_MSG" != *"[skip ci]"* ]]; then
        COMMIT_MSG="$COMMIT_MSG [skip ci]"
    fi

    echo -e "${BLUE}Committing changes: ${BOLD}${COMMIT_MSG}${NC}"
    git commit -m "$COMMIT_MSG"
else
    echo -e "${YELLOW}Working tree clean. No new changes to commit.${NC}"
fi

# 3. Pull & Push Remote Verification
has_remote=$(git remote 2>/dev/null || true)

if [[ -n "$has_remote" ]]; then
    echo -e "${BLUE}Fetching and rebasing with origin/$TARGET_BRANCH...${NC}"
    git fetch origin "$TARGET_BRANCH" --tags 2>/dev/null || true
    git pull --rebase origin "$TARGET_BRANCH" 2>/dev/null || true

    echo -e "${BLUE}Pushing to origin/$TARGET_BRANCH...${NC}"
    git push origin "$TARGET_BRANCH"
    echo -e "${GREEN}✓ Successfully synced with origin/$TARGET_BRANCH!${NC}"

    # Watch CI run if requested
    if [[ "$WATCH_CI" == true ]]; then
        if command -v gh >/dev/null 2>&1; then
            echo -e "${BLUE}Checking for GitHub Actions workflow run...${NC}"
            sleep 3
            latest_run=$(gh run list --branch "$TARGET_BRANCH" --limit 1 --json databaseId --jq '.[0].databaseId' 2>/dev/null || true)
            if [[ -n "$latest_run" ]]; then
                echo -e "${BLUE}Streaming CI logs for run #${latest_run}...${NC}"
                gh run watch "$latest_run" || true
            else
                echo -e "${YELLOW}No active CI run found to watch.${NC}"
            fi
        else
            echo -e "${YELLOW}GitHub CLI (gh) not installed. Skipping --watch.${NC}"
        fi
    fi
else
    echo -e "${YELLOW}Notice: No remote configured. Local commit succeeded.${NC}"
fi

# Exit early if running in non-interactive sync mode
if [[ "$SYNC_ONLY" == true ]]; then
    exit 0
fi

# Deploy Fast-Path: empty commit + push to trigger deploy pipeline (e.g. gh run watch)
if [[ "$DEPLOY_FAST" == true ]]; then
    if [[ "$FORCE_DEPLOY" != true ]]; then
        read -r -p "Trigger deploy pipeline on $TARGET_BRANCH? (y/n) [y]: " deploy_confirm
        if [[ "${deploy_confirm,,}" =~ ^(n|no)$ ]]; then
            echo -e "${YELLOW}Deploy cancelled.${NC}"
            exit 0
        fi
    fi
    echo -e "${BLUE}Creating deploy trigger commit...${NC}"
    git commit --allow-empty -m "deploy: trigger pipeline $(date '+%d-%b-%Y %H:%M')"
    if [[ -n "$has_remote" ]]; then
        git push origin "$TARGET_BRANCH"
        echo -e "${GREEN}✓ Deploy commit pushed to origin/$TARGET_BRANCH!${NC}"
        if command -v gh >/dev/null 2>&1; then
            echo -e "${BLUE}Watching for CI/deploy workflow...${NC}"
            sleep 3
            latest_run=$(gh run list --branch "$TARGET_BRANCH" --limit 1 --json databaseId --jq '.[0].databaseId' 2>/dev/null || true)
            if [[ -n "$latest_run" ]]; then
                gh run watch "$latest_run" || true
            fi
        fi
    fi
    exit 0
fi

# 4. Optional Release Tagging
echo -e "\n${YELLOW}--- Release Pipeline ---${NC}"
if [[ -z "$RELEASE_TAG" ]]; then
    read -r -p "Do you want to publish a release tag now? (y/n) [n]: " trigger_release
else
    trigger_release="y"
fi

if [[ "${trigger_release,,}" == "y" ]]; then
    if [[ -z "$RELEASE_TAG" ]]; then
        read -r -p "Enter version tag (e.g. v1.0.0): " RELEASE_TAG
    fi

    if [[ -n "$RELEASE_TAG" ]]; then
        if git rev-parse -q --verify "refs/tags/$RELEASE_TAG" >/dev/null; then
            echo -e "${RED}Warning: Tag '$RELEASE_TAG' already exists!${NC}"
            read -r -p "Do you want to overwrite it? (y/n) [n]: " replace_tag
            if [[ "${replace_tag,,}" == "y" ]]; then
                git tag -d "$RELEASE_TAG" 2>/dev/null || true
                if [[ -n "$has_remote" ]]; then
                    git push origin --delete "$RELEASE_TAG" 2>/dev/null || true
                fi
            else
                echo -e "${BLUE}Release tagging skipped.${NC}"
                RELEASE_TAG=""
            fi
        fi

        if [[ -n "$RELEASE_TAG" ]]; then
            git tag "$RELEASE_TAG"
            if [[ -n "$has_remote" ]]; then
                git push origin "$RELEASE_TAG"
                echo -e "${GREEN}✓ Release tag '$RELEASE_TAG' created and pushed!${NC}"
            else
                echo -e "${GREEN}✓ Release tag '$RELEASE_TAG' created locally.${NC}"
            fi
        fi
    fi
fi

# 5. Optional Web Deployment Trigger
echo -e "\n${YELLOW}--- Web Deployment Pipeline ---${NC}"
if [[ -z "$DEPLOY_WEB" ]]; then
    read -r -p "Trigger Cloud Web Deployment? (y/n) [n]: " deploy_prompt
    DEPLOY_WEB=${deploy_prompt:-"n"}
fi

if [[ "${DEPLOY_WEB,,}" == "y" ]]; then
    web_tag="web-deploy-$(date +%Y%m%d-%H%M%S)"
    git tag "$web_tag"
    if [[ -n "$has_remote" ]]; then
        git push origin "$web_tag"
        echo -e "${GREEN}✓ Web deployment triggered via tag '$web_tag'!${NC}"
    else
        echo -e "${GREEN}✓ Web deployment tag '$web_tag' created locally.${NC}"
    fi
fi

echo -e "\n${GREEN}✓ All operations completed successfully.${NC}"

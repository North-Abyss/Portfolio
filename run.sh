#!/usr/bin/env bash

# ==============================================================================
# Universal Application Runner (run.sh)
# Intelligent multi-stack launcher for local development, builds, and tests.
# Supports: Node/TS/Web, Flutter, Python, Go, Rust, Docker, and Custom Stacks.
# Usage: ./run.sh [options] [custom_command]
# ==============================================================================

set -e

# Output Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_ROOT"

MODE="dev"
TARGET_PARAM=""
ENV_FILE=".env"
PORT=""
DEVICE="chrome"
TEST_ONLY=""
TEST_QUIET=false
TEST_FAIL_FAST=false

show_help() {
    echo -e "${BOLD}Universal Application Runner (run.sh)${NC}"
    echo ""
    echo "Usage: ./run.sh [options]"
    echo ""
    echo "Options:"
    echo "  --dev             Start in development / live-reload mode (default)"
    echo "  --prod            Start in production mode"
    echo "  --build           Build production assets or binaries"
    echo "  --test            Run automated tests"
    echo "  --only <target>   Scope --test to one test file/module (saves tokens)"
    echo "  -q, --quiet       Compact test output (suppresses noisy banners/passes)"
    echo "  -x, --fail-fast   Stop tests on first failure"
    echo "  --team [args]     Launch btop Team TUI or run team.sh subcommands"
    echo "  --archive-logs    Archive older log.md entries to docs/logs/ & clean caches"
    echo "  --audit           Run template governance and code rules audit"
    echo "  --clean           Kill stale dev processes and clear transient audit artifacts"
    echo "  --package <tgt>   Package application (desktop, web, server)"
    echo "  --deploy <tgt>    Deploy application (pages, server)"
    echo "  --env <file>      Specify custom environment file (default: .env)"
    echo "  --port <port>     Override server port"
    echo "  -d, --device <d>  Flutter target device (e.g., chrome, linux, android)"
    echo "  -h, --help        Show this help message"
    echo ""
    echo "Examples:"
    echo "  ./run.sh                     # Auto-detects stack and starts in dev mode"
    echo "  ./run.sh --build             # Builds the project based on detected stack"
    echo "  ./run.sh --test              # Runs the test suite"
    echo "  ./run.sh --audit             # Runs directory governance & code rules audit"
    echo "  ./run.sh --package desktop   # Packages native desktop app via Tauri v2"
    echo "  ./run.sh --deploy pages      # Deploys static site to GitHub Pages"
    echo "  ./run.sh --clean             # Kills stale processes and cleans workspace/audit"
    exit 0
}

# Parse Arguments
while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --dev) MODE="dev"; shift ;;
        --prod) MODE="prod"; shift ;;
        --build) MODE="build"; shift ;;
        --test) MODE="test"; shift ;;
        --only|--filter) if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then TEST_ONLY="$2"; shift 2; else echo -e "${RED}Error: --only requires a test path/target.${NC}"; exit 1; fi ;;
        -q|--quiet) TEST_QUIET=true; shift ;;
        -x|--fail-fast) TEST_FAIL_FAST=true; shift ;;
        --team) shift; exec "$PROJECT_ROOT/scripts/dev/team.sh" "$@" ;;
        --archive-logs) MODE="archive-logs"; shift ;;
        --audit) MODE="audit"; shift ;;
        --clean) MODE="clean"; shift ;;
        --package) MODE="package"; if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then TARGET_PARAM="$2"; shift 2; else TARGET_PARAM="web"; shift; fi ;;
        --deploy) MODE="deploy"; if [[ -n "${2:-}" && ! "$2" =~ ^- ]]; then TARGET_PARAM="$2"; shift 2; else TARGET_PARAM="pages"; shift; fi ;;
        --env) ENV_FILE="$2"; shift 2 ;;
        --port) PORT="$2"; shift 2 ;;
        -d|--device) DEVICE="$2"; shift 2 ;;
        -h|--help) show_help ;;
        *) break ;;
    esac
done

echo -e "${BOLD}${BLUE}================================================================${NC}"
echo -e "${BOLD}${BLUE}    ⚡ Application Runner: ${MODE^^} MODE                         ${NC}"
echo -e "${BOLD}${BLUE}================================================================${NC}\n"

# 1. Environment File Check
if [[ -f "$ENV_FILE" ]]; then
    echo -e "${GREEN}✓ Loading environment from $ENV_FILE${NC}"
    # Export non-comment lines
    set -a
    # shellcheck disable=SC1090
    [ -f "$ENV_FILE" ] && . "$ENV_FILE"
    set +a
elif [[ -f "config/environments/.env.example" ]]; then
    echo -e "${YELLOW}⚠️  No '$ENV_FILE' found. Initializing from config/environments/.env.example...${NC}"
    cp config/environments/.env.example "$ENV_FILE"
    set -a
    # shellcheck disable=SC1090
    [ -f "$ENV_FILE" ] && . "$ENV_FILE"
    set +a
    echo -e "${GREEN}✓ Created and loaded $ENV_FILE template. Please review values if needed.${NC}"
fi

# 2. Stack Auto-Detection & Dispatch
detect_and_run() {
    # --------------------------------------------------------------------------
    # Archive Logs Mode
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "archive-logs" ]]; then
        ./scripts/dev/archive_logs.sh --clean-tmp "$@"
        return 0
    fi

    # --------------------------------------------------------------------------
    # Audit Mode
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "audit" ]]; then
        echo -e "${BLUE}>>> Running Template Governance, Environment & Code Rules Audit...${NC}\n"
        local audit_failed=0
        if [[ -f "scripts/dev/verify_template.py" ]] && command -v python3 >/dev/null 2>&1; then
            python3 scripts/dev/verify_template.py || audit_failed=1
        fi
        echo ""
        if [[ -f "scripts/dev/verify_env.py" ]] && command -v python3 >/dev/null 2>&1; then
            if [[ -f ".pt-profile" && "$(tr -d '[:space:]' < .pt-profile)" == "showcase" && ! -f "config/environments/.env.example" ]]; then
                echo -e "${BLUE}ℹ Showcase profile: skipping verify_env.py${NC}"
            else
                python3 scripts/dev/verify_env.py || audit_failed=1
            fi
        fi
        echo ""
        if [[ -f "scripts/dev/verify_code_rules.py" ]] && command -v python3 >/dev/null 2>&1; then
            python3 scripts/dev/verify_code_rules.py --src src/ || audit_failed=1
        else
            echo -e "${YELLOW}Skipping: verify_code_rules.py (Python 3 not found or script missing)${NC}"
        fi
        return $audit_failed
    fi

    # --------------------------------------------------------------------------
    # Package Mode
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "package" ]]; then
        local target="${TARGET_PARAM:-web}"
        echo -e "${BLUE}>>> Packaging application for target: ${BOLD}$target${NC}\n"

        case "$target" in
            web|server)
                echo -e "${GREEN}Packaging production ${target} distribution...${NC}"
                MODE="build" detect_and_run "$@"
                echo -e "${GREEN}✔ Production ${target} bundle ready in dist/${NC}"
                return 0
                ;;
            desktop)
                echo -e "${GREEN}Building web bundle for desktop shell...${NC}"
                MODE="build" detect_and_run "$@"

                if [[ -d "config/packaging/desktop" ]]; then
                    echo -e "${BLUE}Checking desktop compilation prerequisites (Tauri v2)...${NC}"
                    if command -v cargo-tauri >/dev/null 2>&1 || (command -v cargo >/dev/null 2>&1 && cargo tauri --version >/dev/null 2>&1); then
                        echo -e "${GREEN}Compiling native desktop binary with Tauri v2...${NC}"
                        (cd config/packaging/desktop && cargo tauri build)
                    else
                        echo -e "${YELLOW}Notice: cargo-tauri is not installed globally.${NC}"
                        echo -e "To compile desktop binaries, install Tauri CLI:"
                        echo -e "  cargo install tauri-cli --version '^2.0.0'"
                        echo -e "  cd config/packaging/desktop && cargo tauri build"
                        echo -e "${GREEN}✔ Frontend distribution ready in dist/ for config/packaging/desktop.${NC}"
                    fi
                else
                    echo -e "${RED}Error: config/packaging/desktop directory not found.${NC}"
                    return 1
                fi
                return 0
                ;;
            *)
                echo -e "${RED}Error: Unknown package target '$target'. Options: web, desktop, server${NC}"
                return 1
                ;;
        esac
    fi

    # --------------------------------------------------------------------------
    # Deploy Mode
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "deploy" ]]; then
        local target="${TARGET_PARAM:-pages}"
        echo -e "${BLUE}>>> Deploying application to: ${BOLD}$target${NC}\n"

        case "$target" in
            pages)
                if [[ -f "scripts/deployment/deploy_gh_pages.sh" ]]; then
                    ./scripts/deployment/deploy_gh_pages.sh "$@"
                else
                    echo -e "${RED}Error: scripts/deployment/deploy_gh_pages.sh not found.${NC}"
                    return 1
                fi
                return 0
                ;;
            server)
                if [[ -f "scripts/deployment/deploy_server.sh" ]]; then
                    ./scripts/deployment/deploy_server.sh "$@"
                else
                    echo -e "${RED}Error: scripts/deployment/deploy_server.sh not found.${NC}"
                    return 1
                fi
                return 0
                ;;
            *)
                echo -e "${RED}Error: Unknown deploy target '$target'. Options: pages, server${NC}"
                return 1
                ;;
        esac
    fi

    # --------------------------------------------------------------------------
    # Clean Mode
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "clean" ]]; then
        echo -e "${YELLOW}>>> Cleaning stale dev processes on common ports...${NC}"
        for port in 3000 5173 8080 8091; do
            if command -v lsof >/dev/null 2>&1; then
                pids=$(lsof -ti :$port 2>/dev/null || true)
                if [[ -n "$pids" ]]; then
                    echo "$pids" | xargs kill -9 2>/dev/null && echo -e "  ${GREEN}✔ Killed process(es) on port $port${NC}" || true
                else
                    echo -e "  Port $port: clean"
                fi
            elif command -v fuser >/dev/null 2>&1; then
                fuser -k $port/tcp 2>/dev/null && echo -e "  ${GREEN}✔ Killed process on port $port${NC}" || echo -e "  Port $port: clean"
            fi
        done

        echo -e "\n${YELLOW}>>> Cleaning transient artifacts in workspace/ & agent caches...${NC}"
        for clean_dir in workspace/audit workspace/tmp; do
            if [[ -d "$clean_dir" ]]; then
                find "$clean_dir" -type f ! -name ".gitkeep" -delete 2>/dev/null || true
                echo -e "  ${GREEN}✔ ${clean_dir}/ cleaned (scaffolding preserved)${NC}"
            fi
        done
        for cache_dir in .agents/skills/system .playwright-mcp .pytest_cache; do
            if [[ -d "$cache_dir" ]]; then
                rm -rf "$cache_dir"
                echo -e "  ${GREEN}✔ ${cache_dir}/ removed${NC}"
            fi
        done
        find . -maxdepth 4 -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true
        rm -f workspace/tmp/*.log workspace/audit/*.log 2>/dev/null || true
        rmdir dist 2>/dev/null || true

        echo -e "\n${GREEN}✔ Full system & workspace cleanup complete.${NC}"
        return 0
    fi

    # --------------------------------------------------------------------------
    # Flutter / Dart
    # --------------------------------------------------------------------------
    if [[ -f "pubspec.yaml" ]]; then
        echo -e "${BLUE}Detected: Flutter Project${NC}"
        case "$MODE" in
            dev)
                echo -e "${GREEN}Running: flutter run -d $DEVICE${NC}"
                flutter run -d "$DEVICE"
                ;;
            build)
                echo -e "${GREEN}Building Flutter bundle...${NC}"
                flutter build web --release || flutter build apk --release
                ;;
            test)
                flutter test
                ;;
            prod)
                flutter run --release
                ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Node.js / TypeScript / Web (Vite, Next.js, Express)
    # --------------------------------------------------------------------------
    if [[ -f "package.json" || -f "src/frontend/package.json" || -f "src/package.json" ]]; then
        local pkg_dir="."
        if [[ -f "src/frontend/package.json" ]]; then
            pkg_dir="src/frontend"
        elif [[ -f "src/package.json" && ! -f "package.json" ]]; then
            pkg_dir="src"
        fi

        echo -e "${BLUE}Detected: Node.js/TypeScript Project (in $pkg_dir)${NC}"

        # Select package manager
        local pm="npm"
        if command -v pnpm >/dev/null 2>&1 && [[ -f "$pkg_dir/pnpm-lock.yaml" ]]; then
            pm="pnpm"
        elif command -v yarn >/dev/null 2>&1 && [[ -f "$pkg_dir/yarn.lock" ]]; then
            pm="yarn"
        elif command -v bun >/dev/null 2>&1 && [[ -f "$pkg_dir/bun.lockb" ]]; then
            pm="bun"
        fi

        # Install dependencies if node_modules is missing
        if [[ ! -d "$pkg_dir/node_modules" ]]; then
            echo -e "${YELLOW}node_modules missing. Installing dependencies with $pm...${NC}"
            (cd "$pkg_dir" && $pm install)
        fi

        case "$MODE" in
            dev)
                echo -e "${GREEN}Starting development server...${NC}"
                (cd "$pkg_dir" && $pm run dev 2>/dev/null || $pm start)
                ;;
            build)
                echo -e "${GREEN}Building production bundle...${NC}"
                (cd "$pkg_dir" && $pm run build)
                ;;
            test)
                (
                    cd "$pkg_dir" || exit 1
                    extra_args=()
                    [[ -n "$TEST_ONLY" ]] && extra_args+=("$TEST_ONLY")
                    [[ "$TEST_QUIET" == true ]] && extra_args+=("--silent")
                    $pm test -- "${extra_args[@]}"
                )
                ;;
            prod)
                echo -e "${GREEN}Starting production server...${NC}"
                (cd "$pkg_dir" && $pm run preview 2>/dev/null || $pm start)
                ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Python
    # --------------------------------------------------------------------------
    if [[ -f "requirements.txt" || -f "pyproject.toml" || -f "Pipfile" ]]; then
        echo -e "${BLUE}Detected: Python Project${NC}"

        # Virtual environment resolution
        local venv_path=""
        if [[ -d ".venv" ]]; then
            venv_path=".venv"
        elif [[ -d "venv" ]]; then
            venv_path="venv"
        elif [[ -d "env" ]]; then
            venv_path="env"
        fi

        if [[ -z "$venv_path" ]]; then
            echo -e "${YELLOW}No virtual environment found. Creating .venv...${NC}"
            python3 -m venv .venv
            venv_path=".venv"
        fi

        echo -e "${GREEN}Activating virtual environment ($venv_path)...${NC}"
        # shellcheck disable=SC1090
        source "$venv_path/bin/activate"

        # Install requirements if needed
        if [[ -f "requirements.txt" && ! -f "$venv_path/.deps_installed" ]]; then
            echo -e "${YELLOW}Installing Python dependencies...${NC}"
            pip install --upgrade pip
            pip install -r requirements.txt
            touch "$venv_path/.deps_installed"
        fi

        # Find entrypoint
        local entry="src/main.py"
        if [[ ! -f "$entry" ]]; then
            entry="main.py"
        fi
        if [[ ! -f "$entry" ]]; then
            entry="app.py"
        fi

        case "$MODE" in
            dev|prod)
                if [[ -f "$entry" ]]; then
                    echo -e "${GREEN}Running $entry...${NC}"
                    python3 "$entry" "$@"
                else
                    echo -e "${RED}Error: Could not locate main.py or app.py${NC}"
                    exit 1
                fi
                ;;
            build)
                echo -e "${GREEN}Building Python distribution...${NC}"
                python3 -m build 2>/dev/null || pip install build && python3 -m build
                ;;
            test)
                local py_target="${TEST_ONLY:-tests/}"
                local pytest_flags="-q --tb=short"
                [[ "$TEST_FAIL_FAST" == true ]] && pytest_flags="$pytest_flags -x"
                pytest "$py_target" $pytest_flags 2>/dev/null || python3 -m unittest ${TEST_ONLY:-discover tests/}
                ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Go
    # --------------------------------------------------------------------------
    if [[ -f "go.mod" ]]; then
        echo -e "${BLUE}Detected: Go Project${NC}"
        case "$MODE" in
            dev|prod)
                go run ./src/... 2>/dev/null || go run main.go
                ;;
            build)
                go build -o bin/app ./...
                ;;
            test)
                go test ./...
                ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Rust
    # --------------------------------------------------------------------------
    if [[ -f "Cargo.toml" ]]; then
        echo -e "${BLUE}Detected: Rust Project${NC}"
        case "$MODE" in
            dev) cargo run ;;
            prod) cargo run --release ;;
            build) cargo build --release ;;
            test) cargo test ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Docker / Docker Compose
    # --------------------------------------------------------------------------
    if [[ -f "compose.yml" || -f "docker-compose.yml" || -f "config/docker/compose.yml" ]]; then
        local compose_file="compose.yml"
        [[ -f "docker-compose.yml" ]] && compose_file="docker-compose.yml"
        [[ -f "config/docker/compose.yml" ]] && compose_file="config/docker/compose.yml"

        echo -e "${BLUE}Detected: Docker Compose Stack ($compose_file)${NC}"
        case "$MODE" in
            dev|prod) docker compose -f "$compose_file" up ;;
            build) docker compose -f "$compose_file" build ;;
            test) docker compose -f "$compose_file" run --rm test ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Static Frontend Showcase Fallback (zero npm/bundler dependencies)
    # --------------------------------------------------------------------------
    if [[ "$MODE" != "test" && -f "src/frontend/index.html" ]]; then
        echo -e "${BLUE}Detected: Static Frontend Showcase (src/frontend/index.html)${NC}"
        case "$MODE" in
            dev|prod)
                echo -e "${GREEN}Serving src/frontend on http://localhost:${PORT:-8080}${NC}"
                python3 -m http.server "${PORT:-8080}" --directory src/frontend
                ;;
            build)
                mkdir -p dist
                cp -r src/frontend/* dist/
                [[ -d "src/themes" ]] && mkdir -p dist/themes && cp -r src/themes/* dist/themes/ 2>/dev/null || true
                echo -e "${GREEN}✔ Built static showcase bundle in dist/${NC}"
                ;;
        esac
        return 0
    fi

    # --------------------------------------------------------------------------
    # Fallback / Custom Entrypoint
    # --------------------------------------------------------------------------
    if [[ "$MODE" == "test" ]]; then
        mkdir -p workspace/tmp
        local fail_log="workspace/tmp/last_test_failure.log"
        local tmp_log="workspace/tmp/.test_run_$$.log"
        local test_failed=0
        local ff_flag=""
        [[ "$TEST_FAIL_FAST" == true ]] && ff_flag="--failfast"

        if [[ "$TEST_QUIET" != true ]]; then
            echo -e "${BLUE}Running test suites${TEST_ONLY:+ (scoped: $TEST_ONLY)}...${NC}"
        fi

        if [[ -n "$TEST_ONLY" ]]; then
            if [[ "$TEST_ONLY" == *.mjs ]]; then
                node --test "$TEST_ONLY" >"$tmp_log" 2>&1 || test_failed=1
            else
                python3 -m unittest "$TEST_ONLY" $ff_flag >"$tmp_log" 2>&1 || test_failed=1
            fi
        else
            {
                if command -v python3 >/dev/null 2>&1 && [[ -d "tests" ]] && compgen -G "tests/test_*.py" > /dev/null; then
                    [[ "$TEST_QUIET" != true ]] && echo -e "${GREEN}Running Python unit tests...${NC}"
                    python3 -m unittest discover -s tests -p "test_*.py" $ff_flag || test_failed=1
                fi
                if command -v node >/dev/null 2>&1 && [[ -d "tests" ]] && compgen -G "tests/*.test.mjs" > /dev/null; then
                    [[ "$TEST_QUIET" != true ]] && echo -e "${GREEN}Running Node.js tests...${NC}"
                    node --test tests/*.test.mjs || test_failed=1
                fi
            } >"$tmp_log" 2>&1
        fi

        if [[ "$test_failed" -ne 0 ]]; then
            mv -f "$tmp_log" "$fail_log"
            echo -e "${RED}✖ Tests failed (compact tail below; full trace saved to $fail_log):${NC}"
            tail -n 35 "$fail_log"
        else
            if [[ "$TEST_QUIET" == true ]]; then
                grep -E "^Ran [0-9]+ test|^OK|pass " "$tmp_log" || cat "$tmp_log"
            else
                cat "$tmp_log"
            fi
            rm -f "$tmp_log"
        fi
        return $test_failed
    fi

    echo -e "${YELLOW}Notice: No specific stack detected.${NC}"
    if [[ -d "src" && -n "$(ls -A src 2>/dev/null)" ]]; then
        echo -e "Application source exists in ${BOLD}src/${NC}."
    else
        echo -e "Please scaffold your application in ${BOLD}src/${NC} or specify run command."
    fi
    echo -e "You can customize ${BOLD}./run.sh${NC} to define your application's start command."
}

# NVM & ~/.local/bin PATH auto-discovery for headless agent shells
if ! command -v node >/dev/null 2>&1; then
    for nvm_bin in "$HOME"/.nvm/versions/node/*/bin; do
        if [[ -d "$nvm_bin" ]]; then
            export PATH="$nvm_bin:$PATH"
            break
        fi
    done
fi
[[ -d "$HOME/.local/bin" ]] && export PATH="$HOME/.local/bin:$PATH"

# Execute Runner
detect_and_run "$@"

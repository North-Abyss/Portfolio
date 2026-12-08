#!/usr/bin/env python3
"""
[WHAT]
Zero-dependency Python Directory Governance & Profile-Aware Template Auditor.

[WHY]
Validates repository structure against the active `.pt-profile` (`showcase`, `app`,
or `full`) so frontend-only showcase projects pass cleanly without backend, Docker,
or desktop boilerplate while full projects keep strict governance.

[USAGE]
  python3 scripts/dev/verify_template.py [--root <path>] [--profile <showcase|app|full>]
  ./run.sh --audit
"""

import os
import re
import sys
from typing import Any, Callable, Dict, List, Optional

DEFAULT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))

GREEN = "\033[32m"
RED = "\033[31m"
YELLOW = "\033[33m"
BLUE = "\033[34m"
BOLD = "\033[1m"
RESET = "\033[0m"

# Incremental profile definitions: showcase -> app -> full
_SHOWCASE_DIRS = [
    "_data",
    "Assets",
    "scripts/dev",
    "scripts/deployment",
    ".agents/skills",
    "workspace/audit",
]
_APP_EXTRA_DIRS = [
    "src/backend",
    "src/database",
    "src/shared",
    "config/ci",
    "config/docker",
]
_FULL_EXTRA_DIRS = [
    "src/integrations",
    "config/packaging/desktop",
    "config/mcp",
    ".githooks",
]

_SHOWCASE_FILES = [
    "AGENTS.md",
    "run.sh",
    "git-sync.sh",
    "agent-memory.md",
    "log.md",
    ".agentignore",
    ".githooks/pre-commit",
    "scripts/deployment/deploy_gh_pages.sh",
]
_APP_EXTRA_FILES = [
    "update-template.sh",
    "src/ARCHITECTURE.md",
    ".agents/hooks.json",
    ".cursorignore",
    "scripts/dev/verify_env.py",
    "docs/APP_SPEC.md.template",
]
_FULL_EXTRA_FILES = [
    "scripts/deployment/deploy_server.sh",
    "scripts/dev/team.sh",
    "scripts/dev/team_ui.py",
    "config/packaging/desktop/README.md",
    ".github/CODEOWNERS.template",
    ".github/ISSUE_TEMPLATE/bounty_task.md",
    "docs/guides/TEAM_WORKFLOW.md",
    "docs/guides/LEARNING_GIT_JIRA_AND_TEAM.md",
]

_SHOWCASE_SKILLS = ["spec-planner", "tdd-implementer", "browser-testing"]
_APP_EXTRA_SKILLS = ["circuit-breaker", "code-review", "template-sync", "doc-governance", "security-auditor"]
_FULL_EXTRA_SKILLS = ["mcp-tooling", "db-migrator", "deploy-orchestrator", "agent-architect"]

PROFILE_SPECS: Dict[str, Dict[str, List[str]]] = {
    "showcase": {
        "dirs": _SHOWCASE_DIRS,
        "files": _SHOWCASE_FILES,
        "skills": _SHOWCASE_SKILLS,
    },
    "app": {
        "dirs": _SHOWCASE_DIRS + _APP_EXTRA_DIRS,
        "files": _SHOWCASE_FILES + _APP_EXTRA_FILES,
        "skills": _SHOWCASE_SKILLS + _APP_EXTRA_SKILLS,
    },
    "full": {
        "dirs": _SHOWCASE_DIRS + _APP_EXTRA_DIRS + _FULL_EXTRA_DIRS,
        "files": _SHOWCASE_FILES + _APP_EXTRA_FILES + _FULL_EXTRA_FILES,
        "skills": _SHOWCASE_SKILLS + _APP_EXTRA_SKILLS + _FULL_EXTRA_SKILLS,
    },
}

CANONICAL_SKILLS = PROFILE_SPECS["full"]["skills"]
PROHIBITED_DIRECTORIES = ["apps", "packages", "pb_data"]


def resolve_profile(root_dir: str, override: Optional[str] = None) -> str:
    """Resolves active template profile from CLI override or `.pt-profile` file."""
    if override and override in PROFILE_SPECS:
        return override
    marker = os.path.join(root_dir, ".pt-profile")
    if os.path.isfile(marker):
        try:
            with open(marker, "r", encoding="utf-8") as fh:
                val = fh.read().strip().lower()
            if val in PROFILE_SPECS:
                return val
        except Exception:
            pass
    return "full"


def _check_required_paths(
    root_dir: str,
    rel_paths: List[str],
    check_fn: Callable[[str], bool],
    label: str,
    errors: List[str],
) -> int:
    """Counts existing required directories or files and appends missing items to errors."""
    checked = 0
    for rel in rel_paths:
        if check_fn(os.path.join(root_dir, rel)):
            checked += 1
        else:
            errors.append(f"Missing {label}: {rel}")
    return checked


def _check_skills(root_dir: str, skills: List[str], errors: List[str], warnings: List[str]) -> int:
    """Verifies canonical skills for the active profile exist with valid frontmatter."""
    checked = 0
    skills_base = os.path.join(root_dir, ".agents/skills")
    for skill_name in skills:
        skill_file = os.path.join(skills_base, skill_name, "SKILL.md")
        if not os.path.isfile(skill_file):
            errors.append(f"Missing canonical skill: .agents/skills/{skill_name}/SKILL.md")
            continue
        try:
            with open(skill_file, "r", encoding="utf-8") as f:
                content = f.read()
            has_name = bool(re.search(r"name:\s*[a-zA-Z0-9_-]+", content))
            has_desc = bool(re.search(r"description:\s*.+", content))
            if has_name and has_desc:
                checked += 1
            else:
                warnings.append(f"Skill .agents/skills/{skill_name}/SKILL.md missing valid YAML frontmatter")
        except Exception as err:
            errors.append(f"Could not read skill file: {skill_name} ({err})")
    return checked


def _check_prohibited_dirs(root_dir: str, errors: List[str]) -> None:
    """Flags any prohibited legacy top-level directories if present."""
    for prohib_dir in PROHIBITED_DIRECTORIES:
        if os.path.isdir(os.path.join(root_dir, prohib_dir)):
            errors.append(f"Prohibited directory detected: {prohib_dir}/ (Violates single-source PT governance)")


def run_audit(root_dir: str = DEFAULT_ROOT, profile: Optional[str] = None) -> Dict[str, Any]:
    """
    [WHAT]
    Executes profile-aware directory governance audit against the PT specification.

    [WHY]
    Ensures structural drift does not accumulate while allowing showcase/app repos to stay lean.
    """
    active_profile = resolve_profile(root_dir, profile)
    spec = PROFILE_SPECS[active_profile]
    errors: List[str] = []
    warnings: List[str] = []
    checked_dirs = _check_required_paths(root_dir, spec["dirs"], os.path.isdir, "required directory", errors)
    checked_files = _check_required_paths(root_dir, spec["files"], os.path.isfile, "canonical file", errors)
    checked_skills = _check_skills(root_dir, spec["skills"], errors, warnings)
    _check_prohibited_dirs(root_dir, errors)

    return {
        "passed": len(errors) == 0,
        "profile": active_profile,
        "errors": errors,
        "warnings": warnings,
        "stats": {
            "directories_checked": checked_dirs,
            "directories_total": len(spec["dirs"]),
            "files_checked": checked_files,
            "files_total": len(spec["files"]),
            "skills_checked": checked_skills,
            "skills_total": len(spec["skills"]),
        },
    }


def _print_audit_list(title: str, items: List[str], color: str, icon: str) -> None:
    """Formats warning or error lists consistently."""
    if not items:
        return
    print(f"\n{color}{BOLD}{title} ({len(items)}):{RESET}")
    for item in items:
        print(f"  {color}{icon} {item}{RESET}")


def main() -> None:
    """CLI entrypoint for profile-aware directory governance audit."""
    args = sys.argv[1:]
    if "-h" in args or "--help" in args:
        print(f"{BOLD}verify_template.py{RESET} - PT Profile-Aware Directory & Skill Auditor")
        print("\nUsage: python3 scripts/dev/verify_template.py [--root <path>] [--profile showcase|app|full]")
        sys.exit(0)

    root_arg = DEFAULT_ROOT
    if "--root" in args:
        idx = args.index("--root")
        if idx + 1 < len(args):
            root_arg = os.path.abspath(args[idx + 1])

    profile_arg = None
    if "--profile" in args:
        idx = args.index("--profile")
        if idx + 1 < len(args):
            profile_arg = args[idx + 1].lower()

    res = run_audit(root_arg, profile_arg)
    stats = res["stats"]
    print(f"{BOLD}{BLUE}=== Running PT Template Governance Audit (profile: {res['profile']}) ==={RESET}")
    print(f"Auditing target: {root_arg}\n")
    print(f"{GREEN}✔ Directories verified:{RESET} {stats['directories_checked']}/{stats['directories_total']}")
    print(f"{GREEN}✔ Canonical files verified:{RESET} {stats['files_checked']}/{stats['files_total']}")
    print(f"{GREEN}✔ On-demand skills verified:{RESET} {stats['skills_checked']}/{stats['skills_total']}")

    _print_audit_list("Warnings", res["warnings"], YELLOW, "⚠️ ")
    if not res["passed"]:
        _print_audit_list("Audit Failures", res["errors"], RED, "✖")
        print(f"\n{RED}Template governance audit failed.{RESET}")
        sys.exit(1)

    print(f"\n{GREEN}{BOLD}✔ All directory governance & template checks passed successfully!{RESET}")
    sys.exit(0)


if __name__ == "__main__":
    main()

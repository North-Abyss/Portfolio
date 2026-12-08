---
name: browser-testing
description: Autonomous browser verification skill using headless Chromium/Playwright to test localhost web apps, inspect DOM, capture screenshots, and detect console errors.
---

# Autonomous Browser Testing Skill

Verify web apps, responsive layouts, and interactive UI flows deterministically without IDE browser plugins.

## Golden Rules

1. **Launch & Verify:** Start local dev server (`./run.sh --dev &`) and run `./scripts/dev/verify_web.sh http://localhost:8080` (or Playwright MCP).
2. **Mandatory Artifact Storage:** Save ALL screenshots, recordings, and console logs strictly to:
   - `workspace/audit/<timestamp>_<view>.png`
   - `workspace/audit/console_<timestamp>.log`
3. **Zero Media Leaks:** Never write media or log files to repository root or tracked `src/` directories.
4. **Cleanup Hygiene:** Purge temporary audit media with `./run.sh --clean` after verification.

## Verification Gate

```bash
./scripts/dev/verify_web.sh http://localhost:8080
```

- [ ] HTTP 200 on load and zero unhandled JavaScript console exceptions.
- [ ] Key UI elements present; form/interaction completes with expected DOM mutation.
- [ ] All screenshots/logs confined inside `workspace/audit/` and cleanable via `./run.sh --clean`.

## References

- Structured Audit Report Protocol & viewport templates: [references/audit_report_template.md](references/audit_report_template.md)

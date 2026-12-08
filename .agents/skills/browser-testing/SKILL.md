---
name: browser-testing
description: Autonomous browser verification skill using headless Chromium/Playwright or curl to test local static pages, capture screenshots, and detect console errors.
---

# Autonomous Browser Testing Skill

Verify static pages, responsive layouts, and interactive UI flows deterministically.

## Golden Rules

1. **Launch & Verify:** Start local server (`python3 -m http.server 8080 &`) and run `./scripts/dev/verify_web.sh http://localhost:8080` (or Chrome DevTools / Playwright MCP).
2. **Mandatory Artifact Storage:** Save ALL screenshots, recordings, and console logs strictly to:
   - `workspace/audit/<timestamp>_<view>.png`
   - `workspace/audit/web_console.log`
3. **Zero Media Leaks:** Never write media or log files to repository root or tracked asset directories.
4. **Cleanup Hygiene:** Purge temporary audit media inside `workspace/audit/` after verification.

## Verification Gate

```bash
./scripts/dev/verify_web.sh http://localhost:8080
```

- [ ] HTTP 200 on load and zero unhandled JavaScript console exceptions.
- [ ] Key UI elements present; lazy loading & theme toggle behave cleanly.
- [ ] All screenshots/logs confined inside `workspace/audit/`.

## References

- Structured Audit Report Protocol & viewport templates: [references/audit_report_template.md](references/audit_report_template.md)

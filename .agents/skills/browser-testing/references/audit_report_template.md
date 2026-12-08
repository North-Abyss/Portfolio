# Browser Testing: Structured Audit Report Template

When requested to perform a visual audit or diagnose UI bugs, structure findings using this format and confine all media outputs to `workspace/audit/`.

```markdown
### 1. Audit Objective & Target URL
- URL: http://localhost:...
- Target Viewport: Desktop (1280x800) / Mobile (375x812)

### 2. Execution Trajectory
- Navigated to target, verified HTTP 200.
- Captured screenshot: `workspace/audit/<timestamp>_<view>.png`
- Inspected console logs (`workspace/audit/console_<timestamp>.log`): 0 errors detected.

### 3. Visual & Functional Findings
- Layout integrity: Verified (no overflow, clipping, or broken grid).
- Interactive states: Verified hover, focus, form submission, and expected DOM mutation.

### 4. Remediation & Cleanup
- Fixes applied (if any).
- Cleanup: Run `./run.sh --clean` when audit artifacts are no longer needed.
```

## Execution Workflow
1. Start local dev server in background:
   ```bash
   ./run.sh --dev &
   ```
2. Run autonomous verification script or Playwright MCP:
   ```bash
   ./scripts/dev/verify_web.sh http://localhost:8080
   ```
3. Store all screenshots and console logs strictly in `workspace/audit/`.
4. Purge temporary artifacts before commit/sync:
   ```bash
   ./run.sh --clean
   ```

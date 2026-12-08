# Browser Testing: Structured Audit Report Template

When requested to perform a visual audit or diagnose UI bugs, structure findings using this format and confine all media outputs to `workspace/audit/`.

```markdown
### 1. Audit Objective & Target URL
- URL: http://localhost:8080/...
- Target Viewport: Desktop (1280x800) / Mobile (375x812)

### 2. Execution Trajectory
- Navigated to target, verified HTTP 200.
- Captured screenshot: `workspace/audit/<timestamp>_<view>.png`
- Inspected console logs (`workspace/audit/web_console.log`): 0 errors detected.

### 3. Visual & Functional Findings
- Layout integrity: Verified (no overflow, clipping, or broken grid).
- Interactive states: Verified hover, focus, theme toggle, and lazy loading.

### 4. Remediation & Cleanup
- Fixes applied (if any).
- Cleanup: Purge `workspace/audit/` when audit artifacts are no longer needed.
```

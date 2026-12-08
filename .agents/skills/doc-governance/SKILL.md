---
name: doc-governance
description: Enforces concise What & Why docblocks on scripts/JS helpers and keeps Portfolio docs/data synchronized.
---

# Doc Governance Skill (Portfolio Edition)

Use this skill when adding or modifying JavaScript helpers (`script.js`) or Python/Bash tooling (`scripts/dev/`).

## The What & Why Rule
Every non-trivial helper function or script should include:
1. **Summary (WHAT):** 1-sentence description of behavior.
2. **Rationale (WHY):** Why it exists or what edge case it guards against (e.g., GitHub OpenGraph HTTP 429 rate limits).
3. **Contract:** Parameters / return values where non-obvious.

## Portfolio Parity Checklist
- [ ] `_data/data.js` and `Assets/resume-data.json` remain 1:1 synchronized.
- [ ] No hardcoded hex colors in UI markup (use `style.css` custom properties).
- [ ] Run `python3 scripts/dev/verify_portfolio.py` before committing.

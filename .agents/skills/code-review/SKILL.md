---
name: code-review
description: Performs fresh-context adversarial code reviews on git diffs for static web changes, data parity, and design token hygiene.
---

# Fresh-Context Code Review Skill

Use this skill at the end of a feature implementation before syncing via `./git-sync.sh`.
**Golden Rule:** _"Never let an agent grade its own homework in the same session."_

## Review Protocol

1. **Analyze Diff Only:**
   - Inspect `git diff` against `origin/main` or `HEAD~1`.
   - Do not assume previous explanations from prior messages were correct.
2. **Boolean Pass/Fail Rubrics (Deterministic Grading):**
   - Grade every gate strictly as **PASS / FAIL**:
   - [ ] **No Framework Bloat:** Pure Vanilla HTML5 / CSS3 / JS only (no React, Tailwind, Vite, or bundlers).
   - [ ] **Data Parity:** `_data/data.js` and `Assets/resume-data.json` remain 1:1 synchronized.
   - [ ] **Negative Space Check:** Zero unintended edits to unrelated pages or assets.
   - [ ] **Design Token Hygiene:** Zero hardcoded hex colors in UI markup; High Gloss Mono `style.css` tokens preserved across dark/light themes.
   - [ ] **What & Why Documentation:** New/modified JS helpers or scripts include concise What & Why docblocks.
   - [ ] **Verification Gate:** `python3 scripts/dev/verify_portfolio.py` and `./scripts/dev/verify_web.sh` pass with zero errors.
3. **Verdict Output:**
   - **PASS:** All boolean gates satisfied; ready for `./git-sync.sh`.
   - **REJECT:** List failed boolean gates with exact `file:line` findings and required fixes.

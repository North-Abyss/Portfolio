---
name: circuit-breaker
description: Hard quota and loop circuit breaker. Stops runaway token loops after two failed attempts and outputs a structured Stuck Brief.
---

# Circuit Breaker Skill (The Two-Strike Rule)

Use this skill whenever an agent attempts to fix a bug, build error, or failing check.
**Goal:** Prevent burning API quotas, hallucinating cyclical fixes, or corrupting working code.

## The Two-Strike Rule
If a check or script fails **TWO CONSECUTIVE TIMES** on the same issue:
1. **HALT IMMEDIATELY:** Do not make a 3rd blind edit or rerun the failing command.
2. **Revert or Stash Dangerous Changes:** Use `git restore` on uncommitted files if a working state broke.
3. **Emit a Stuck Brief:** Output:
   - **Attempts Made** (Attempt 1 & Attempt 2)
   - **Exact Error Output** (critical 5–10 lines)
   - **Root-Cause Hypothesis**
   - **Two Proposed Options** (awaiting user decision)

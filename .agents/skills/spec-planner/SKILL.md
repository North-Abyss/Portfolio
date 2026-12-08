---
name: spec-planner
description: Creates concise, contract-first task specifications (<100 lines) for coding agents without writing code or wasting tokens.
---

# Spec Planner Skill (Quota-Saver & Architecture Anchor)

Use this skill when defining a new feature, API endpoint, bug fix, or refactor.
**Goal:** Produce a razor-sharp specification in `specs/<task-name>.md` using under 100 lines.

## Strict Rules
1. **NO Full Implementation Code:** Never output application code or full function bodies. Only output type definitions, schemas, and signatures.
2. **NO Repo-Wide Dumps:** Never request or ingest entire files unless directly modified. Work with `git ls-files` and targeted interfaces.
3. **Mandatory Pass/Fail Assertions:** Every spec must contain explicit, verifiable assertions (e.g. `test_user_login returns 200 and JWT`).

## Spec Document Structure (`specs/<task-name>.md`)

```markdown
# Spec: [Short Feature / Fix Name]

## 1. Scope & Boundaries
- Target Files: [exact list of files to create or touch]
- Untouched Files: [explicit boundaries agent must not alter]

## 2. Interface & Data Contracts
- Input Schema / Types:
- Output Schema / Types:
- Error Codes & Edge Cases:

## 3. Deterministic Test Assertions
1. Assertion 1: [Condition -> Expected Result]
2. Assertion 2: [Edge case -> Expected Error]

## 4. Verification Command
- Test Command: `./run.sh --test` or `npm test`
- Linter / Build Command: `./run.sh --build`
```

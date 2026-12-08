---
name: tdd-implementer
description: Executes tasks via a strict Test-Driven Development (TDD) red-green verification loop using terminal compilers and test runners.
---

# TDD Implementer Skill (Deterministic Execution)

Use this skill when implementing a task from a spec file (`specs/<task-name>.md`).
**Goal:** Eliminate hallucinations and unforced errors by forcing real compiler and test feedback.

## The Execution Cycle

```
[ Read Spec ] ──► [ Write Failing Test ] ──► [ Run Test (Red ❌) ]
                                                      │
    ┌─────────────────────────────────────────────────┘
    ▼
[ Write Minimal Code ] ──► [ Run Test (Green ✅) ] ──► [ Refactor & Verify Build ]
```

## Step-by-Step Directives
1. **Never write feature code before tests:**
   - Look at Section 3 of `specs/<task-name>.md`.
   - Create or update the test file in `tests/unit/` or `tests/e2e/`.
   - Run `./run.sh --test`. Ensure the test fails for the expected reason (Red).
2. **Implement the minimal code:**
   - Modify only the files listed under Target Files.
   - Do not add unrequested abstractions or dependencies.
3. **Run the compiler and test suite (Low-Token Scoped Loop):**
   - While fixing bugs or iterating, scope tests to the modified module in quiet mode: `./run.sh --test --only <test_file> --quiet -x`.
   - Inspect failures via `tail -n 35 workspace/tmp/last_test_failure.log` or `rg -n` rather than re-running or reading whole logs.
   - Run the full `./run.sh --test` and `./run.sh --build` only once at the end when local scoped tests pass.
4. **Trigger Circuit Breaker on repeated failures:**
   - Follow the `circuit-breaker` skill if the test fails 2 consecutive times on the same root cause.

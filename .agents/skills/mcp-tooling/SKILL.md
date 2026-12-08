---
name: mcp-tooling
description: Explains how to utilize the core MCP servers (Playwright, Chrome DevTools, Google Stitch, Memory, Fetch) plus extended profiles for token-efficient agentic development.
---

# MCP Tooling Skill

Select the lightest MCP server for the task and keep audit artifacts strictly confined.

## Core MCP Selection Router

| Need                         | Preferred MCP Tool                         | Why                                                                    |
| ---------------------------- | ------------------------------------------ | ---------------------------------------------------------------------- |
| **E2E UI & Web Actions**     | `playwright` (`browser_*`)                 | Native clicking, typing, navigation, form fills, responsive checks.    |
| **Deep Technical Debugging** | `chrome-devtools`                          | CSS inspection, network waterfalls, Lighthouse, performance profiling. |
| **Generative UI Design**     | `stitch` (`stitch_*`)                      | Generative UI screens, variants, and design systems.                   |
| **Long-Term Fact Storage**   | `memory` (`create_entities`)               | Persists architecture facts across context resets.                     |
| **Clean Web Docs & Cloud**   | `fetch`, `context7`, `developer-knowledge` | Markdown doc extraction; live library/framework docs.                  |

## Golden Rules (Token Efficiency & Artifact Confinement)

1. **Confine Audit Artifacts:** Save every screenshot, recording, and HAR dump strictly in `workspace/audit/` (never root or `Assets/`).
2. **Avoid Massive DOM Dumps:** Use targeted CSS/role selectors and compressed viewports (`1280x720` or `375x812`).
3. **Store Architecture Once:** Persist stable patterns in `memory` MCP or `agent-memory.md`; never guess library APIs when `context7`/`fetch_markdown` can verify them.

## References

- Extended profiles (`github`, `sqlite`, `context7`, `sequential-thinking`, `developer-knowledge`) & recipes: [references/extended_profiles.md](references/extended_profiles.md)

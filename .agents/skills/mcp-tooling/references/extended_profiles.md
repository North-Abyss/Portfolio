# MCP Tooling: Extended Profiles & Documentation Recipes

## Extended Community MCP Profiles
In addition to the 5 core servers (`playwright`, `chrome-devtools`, `stitch`, `memory`, `fetch`), Portfolio sessions can use:
- **`github`**: Query repository issues, draft PR reviews, inspect commits.
- **`sqlite`**: Inspect local database schemas and queries.
- **`context7`**: Fetch live, version-accurate documentation.
- **`sequential-thinking`**: Structured scratchpad for complex multi-file refactoring.
- **`developer-knowledge`**: Official Google Cloud & developer documentation retrieval.

## Live Documentation Recipe
- **SDKs & Frameworks:** Prefer `context7` (`resolve-library-id` -> `query-docs`) over stale memory.
- **Google Cloud / Platform APIs:** Use `developer-knowledge` MCP via the Google Cloud Developer Plugin.
- **Raw Web Docs:** Use `fetch_markdown` or `fetch_readable` (strips navigation chrome and cuts ~80% noise tokens).
- **Token Hygiene:** Confine screenshots/HAR dumps to `workspace/audit/`, use targeted CSS/role selectors, compress viewports (`1280x720` or `375x812`), and persist stable facts once in `memory` MCP or `agent-memory.md`.

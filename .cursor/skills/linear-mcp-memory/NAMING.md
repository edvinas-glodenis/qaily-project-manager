# Naming conventions, labels, mandatory fields

Single source of truth for what an AI-created Linear entity must look like.

## Naming

### Projects
- **Name:** human-readable title (e.g. `Qaily Playwright Reporter`).
- **Local slug (config key):** `kebab-case` (e.g. `playwright-reporter`). This is **our** key inside `.linear/config.json`; not Linear's URL slug.

### Milestones (= epics)
- Format: `M{n}: {Title}` — e.g. `M0: Setup`, `M1: MVP reporter`, `M2: Polish`.
- Stable order. Renaming preserves the UUID; the cached id keeps working.

### Issue titles
- Format: `[{type}] {area}: {verb-led description}`
- ≤80 chars.
- Imperative mood, lowercase after the prefix (proper nouns excepted).
- Examples:
  - `[feat] reporter: stream events to JSON`
  - `[chore] brand: replace placeholder logo`
  - `[bug] reporter: crash on empty test suite`
  - `[docs] content: Medium article on AI-readable reports`
  - `[spike] reporter: evaluate llms.txt spec`

### Sub-issue titles
- Same format; scope the description to the parent's domain.
- Optionally append `(child of QAI-12)` if the parent isn't obvious.
- Max 2 levels deep (parent → sub-issue). Deeper structure = split into siblings.

### Documents
- **Master PRD title:** `PRD: {Project Name}`.
- **Per-milestone PRD (optional):** `PRD: {Project Name} — {Milestone Name}`.

### Cross-references
- Always use Linear issue identifiers (e.g. `QAI-123`), **never** UUIDs in user-facing text or PRDs.
- For local files, use repo-relative paths.

## Labels (workspace-scope unless noted)

Linear supports **label groups** (`isGroup: true`). Use groups so labels are organized and the LLM can filter by group prefix.

### Group: `ai` (AI provenance — workspace-scope)
- `ai/created` — created by an AI agent.
- `ai/updated` — last edited by an AI agent.
- `ai/needs-review` — agent needs human input or decision.

### Group: `type` (work type — workspace-scope)
- `type/feature`
- `type/bug`
- `type/chore`
- `type/spike`
- `type/docs`

### Group: `area` (domain — workspace-scope or team-scope)
- `area/playwright`
- `area/brand`
- `area/content`
- `area/community`
- (extend as new projects appear)

### Flat labels
- `blocked` — quick filter for stuck items. Apply when `blockedBy` is non-empty so it's surface-able without a relations call.

### Colors (suggested)
- `ai/*` — purple family.
- `type/*` — yellow / green / red / blue / grey (one per type).
- `area/*` — orange family.
- `blocked` — red.

## Mandatory fields matrix — AI-created issues

| Field | Required | Source / rule |
|---|---|---|
| `team` | yes | `config.default_team` |
| `project` | yes | `config.current_project` → id |
| `title` | yes | Naming format above |
| `description` | yes | TEMPLATES.md issue body, **≤250 words** |
| `state` | yes | default `config.states.{team}.todo` |
| `labels` | yes | must include **`ai/created`** + one **`type/*`** + one **`area/*`** |
| `priority` | yes | `0`=None, `1`=Urgent, `2`=High, `3`=Medium, `4`=Low — explicit, no implicit None |
| `milestone` | when applicable | when the issue belongs to an epic |
| `parentId` | when sub-issue | parent issue UUID/identifier |
| `links` | recommended | PRD doc link + key file paths (append-only) |
| `blockedBy` / `blocks` | when applicable | Linear native dependency edges (append-only) |
| `assignee` | optional | `"me"` for self-claim, or omit |
| `dueDate` | optional | ISO date when a deadline exists |
| `estimate` | optional | numeric estimate if the team uses pointing |

## Mandatory fields — PRD documents

| Field | Required | Rule |
|---|---|---|
| `title` | yes | `PRD: {Project Name}` (or `PRD: {Project} — {Milestone}`) |
| `project` (parent) | yes | exactly one parent on creation |
| `content` | yes | Markdown matching the PRD template; **no issue lists embedded** |
| `id` (on update) | yes | always pass to update in place; never re-create |
| `icon` | optional | e.g. `:scroll:` |

## State transitions (the lifecycle the agent must enforce)

```mermaid
stateDiagram-v2
    [*] --> Todo: created with ai/created
    Backlog --> Todo: user moves up
    Todo --> InProgress: save_issue state plus ai/updated
    InProgress --> Done: save_issue state plus final comment
    InProgress --> Cancelled: save_issue state plus reason comment
    InProgress --> Todo: reopened or scope deferred
    Done --> [*]
    Cancelled --> [*]
```

Rules:
- **Take to work:** state → `In Progress`. Add label `ai/updated`. Optional comment "Picking up".
- **Block:** add `blockedBy` edge to the blocker(s); add label `blocked`. Comment with the blocker's identifier and reason (≤80 w).
- **Unblock:** `removeBlockedBy` or wait for the blocker's done state; remove the `blocked` label via Linear UI (this MCP can't remove labels, only append).
- **Scope change:** update title/description with `save_issue { id }`. For splits, create child issues with `parentId`. Append a one-liner to PRD change log + `save_document` sync (required).
- **Cancel:** state → `Cancelled` + comment with reason; update PRD change log if the cancel reverses planned scope.
- **Done:** state → `Done` + final comment with PR / commits / paths. **Strategic work:** PRD sections + change log must be synced before Done (WORKFLOWS.md §4).

## Cross-cutting rules

- **No raw UUIDs in user-facing text.** Always show `identifier` (`QAI-12`) + title.
- **No issue lists in PRDs.** Issue listings are dynamic; fetch via `list_issues`.
- **One canonical PRD doc per project.** Updated in place. Per-milestone PRDs only when the milestone is large.
- **Comments are short.** ≤80 words. Use threads (`parentId`) instead of long monologues.
- **Labels replace on update.** Despite MCP docs saying append-only, empirical testing shows `save_issue { labels: [...] }` replaces the label set. Always pass the full intended label array (e.g. `["ai/created","ai/updated","type/chore","area/playwright"]`) on every update — never pass just the new label alone.

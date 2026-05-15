# Linear MCP tools — Qaily cheat sheet

Server name in Cursor: **user-Linear** (see `.cursor/mcp.json` once configured). Pass IDs from `.linear/config.json` after bootstrap; pass names only at bootstrap or when querying for the first time.

## Tools used in this workflow

| Tool | Purpose |
|------|---------|
| `list_teams` | Resolve `default_team` + `team_id` |
| `list_projects` | Find / pick project; cache id |
| `get_project` | Bootstrap validation; rename-resilience |
| `save_project` | Create / update project metadata (rare) |
| `list_issue_statuses` | Map workflow columns → UUIDs per team |
| `list_issue_labels` | Resolve label UUIDs |
| `create_issue_label` | Create missing canonical labels (incl. label groups via `isGroup: true` + child via `parent`) |
| `list_milestones` | List milestones in a project |
| `save_milestone` | Create / update an epic milestone |
| `get_milestone` | One milestone's details |
| `list_documents` | Find existing PRD docs by `projectId` + `query` |
| `get_document` | Fetch a doc when local mirror is missing |
| `save_document` | Create OR update PRD in place (pass `id` to update) |
| `save_issue` | Create OR update an issue (pass `id` to update; labels/links append) |
| `get_issue` | Single-issue full read; `includeRelations: true` for blockers |
| `list_issues` | Filtered listing for queues, status overviews |
| `list_comments` | Read recent thread / inline comments |
| `save_comment` | Progress notes, decisions, replies (use `parentId` for replies) |
| `list_cycles` | Optional: sprint context |

## Token-saving args

### `list_issues`

Server-side filters: `project`, `state`, `label`, `parentId`, `priority`, `cycle`, `assignee`, `query`, `updatedAt` (ISO duration like `-P30D`), `createdAt`. Default `limit: 50`; for context-bound flows use **`limit: 10–25`**. Pagination via `cursor`.

Prefer:
- `state` (single state name/type) over `query`.
- `label` over scanning body text.
- `updatedAt: "-P7D"` for "what changed this week" — much cheaper than full listing.
- `orderBy: "updatedAt"` so the most relevant comes first; truncate after `limit`.

### `get_issue`

Use `includeRelations: true` **only** when starting work — returns `blocks` / `blockedBy` / `relatedTo` / `duplicateOf` in the same call. Otherwise omit (saves payload).

### `save_issue`

- **Create:** `team` + `title` required; everything else optional.
- **Update:** pass `id`; only the fields you set are touched.
- **Labels behave as a replace, not append, in practice.** Despite the MCP description saying append-only, empirical testing shows that passing `labels: ["ai/updated"]` on an update *replaces* the existing label set. **Always pass the full desired label set on every `save_issue` update** (e.g. `labels: ["ai/created", "ai/updated", "type/chore", "area/playwright"]`).
- **links / blocks / blockedBy / relatedTo arrays are append-only.** To remove relations, use `removeBlocks`, `removeBlockedBy`, `removeRelatedTo`.
- **Assignee field is `assignee`** (string: user id, name, email, or "me"), **not** `assigneeId`. Null removes.
- `parentId` for sub-issues. Null removes.
- `state` accepts state type, name, or ID. Prefer the cached UUID from `config.states.{team}.{key}`.

### `save_comment`

- One of `issueId` / `projectId` / `initiativeId` / `documentId` / `milestoneId` is required (parent reference).
- Use `parentId` (a comment id) to reply in-thread; thread type is inherited.
- Comments on **documents** become inline anchored comments if Linear infers a quoted snippet from the surrounding text.

### `save_document`

- **Update in place:** pass `id` + new `content`. No "v2" doc spam (this is the big win over Plane).
- **Create:** pass `title` + exactly one parent (`project` / `issue` / `initiative` / `cycle`).
- **Content is Markdown**, no HTML required. Literal newlines (no `\n` escapes).

### `save_milestone`

- `project` required.
- `name` required when creating; `targetDate` optional.

### `create_issue_label`

- `name` required; `color` (hex) recommended for human visibility.
- Omit `teamId` for **workspace-scope labels** (preferred for `ai/*`, `type/*`).
- For label **groups**: first create with `isGroup: true`, then create children with `parent: "<group-name>"`.

### `list_documents`

Filters: `projectId`, `initiativeId`, `creatorId`, `query`, `updatedAt`. Use `query: "PRD"` to locate the canonical doc by title.

## Config file shape

See [`examples/.linear/config.example.json`](../../../examples/.linear/config.example.json) for shape. The installer may seed `.linear/config.example.json` until first bootstrap; the agent deletes that file (and `.linear/prds/_template.md`) once `.linear/config.json` is written. **Placeholder values** in the example are filled from your workspace at bootstrap. UUIDs are stable across Linear renames; names are display-only and self-heal.

## Troubleshooting

- **401 / 403:** auth issue — re-auth the Linear MCP (the `plugin-linear-linear` server may need `mcp_auth`). Do not silently fall back.
- **404 on a cached id** (project, issue, label, doc): the entity was deleted or moved. Drop the cached id and re-bootstrap that key.
- **Label not found on create:** check it doesn't already exist with different case (`ai/created` vs `AI/Created`). Linear labels are case-insensitive for lookup.
- **Label group ordering:** if a flat label (e.g. `ai/created`) was created *before* its group (`ai`), you can't move it into the group — Linear rejects duplicate names. The flat label still works for filtering; it just appears ungrouped in the UI. Next time: create groups first (`isGroup: true`), then children with `parent: "<group-name>"`.
- **Creating group labels before children:** `create_issue_label { name: "ai", isGroup: true }`, then `create_issue_label { name: "ai/created", parent: "ai" }`. Group must exist before child.
- **Doc seems to "duplicate" after sync:** you called `save_document` without `id`. Always pass `id` for updates; persist returned id to `prd_doc_id` after first create.
- **PRD drift / conflict detected:** `prd_last_synced_at` says one thing, `remote.updatedAt` and/or local `mtime` say another. See [WORKFLOWS.md §1 step 8](WORKFLOWS.md) for the decision matrix. Two specific cases:
  - **Remote-only drift:** silent auto-pull is correct; the agent should `get_document { id }`, overwrite local, update `prd_last_synced_at`, and tell the user in one line.
  - **Both moved (conflict):** never auto-resolve. Show `remote.updatedAt` + `local.mtime`, optionally a diff, and let the user pick keep-local / pull-remote / manual-merge. After resolution, update `prd_last_synced_at` to the new `updatedAt`.
  - **`prd_last_synced_at` missing or null:** first-ever bootstrap; if `prd_doc_id` is set, pull once to seed local; otherwise leave alone until first plan approval.
- **Wrong state on update:** state names differ per team. Use the cached UUID from `states.{team}.{key}`, not the raw type name.
- **Multiple matches on a `query`:** narrow with `team`, `project`, or `state`. Or list-then-pick.

## Quick examples

Create a feature issue under a milestone:

```
save_issue {
  team: "QAI",
  project: "<project-uuid>",
  milestone: "M1: MVP reporter",
  title: "[feat] reporter: stream Playwright events to JSON",
  description: "<≤250 words, TEMPLATES.md issue body>",
  state: "<states.QAI.todo>",
  labels: ["ai/created", "type/feature", "area/playwright"],
  priority: 2,
  links: [{url: "https://example.com/prd", title: "PRD section"}]
}
```

Start work:

```
save_issue { id: "QAI-12", state: "<states.QAI.in_progress>", labels: ["ai/updated"] }
```

Close it:

```
save_issue { id: "QAI-12", state: "<states.QAI.done>" }
save_comment { issueId: "QAI-12", body: "Done: …\nArtifacts:\n- PR: <url>\n- Files: …" }
```

Update the PRD (in place):

```
save_document { id: "<prd_doc_id>", content: <markdown> }
```

Pick next ticket:

```
list_issues { project: "<id>", state: "Todo", label: "ai/created", limit: 10, orderBy: "updatedAt" }
```

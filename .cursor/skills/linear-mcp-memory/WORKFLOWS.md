# Workflows (Linear MCP + Qaily)

MCP server: **user-Linear**. See [REFERENCE.md](REFERENCE.md) for tool names and arg shapes, [TEMPLATES.md](TEMPLATES.md) for body templates, [NAMING.md](NAMING.md) for conventions.

## 0. Preconditions

- The Linear MCP server is auth'd via your Linear account (no workspace string in config required to make API calls).
- One Linear team exists; one Linear project per "product / stream" you want to track.
- `.linear/config.json` is gitignored (cache of UUIDs; rename-resilient). Installer seeds `config.example.json` and `prds/_template.md` only until first bootstrap; then the agent removes them. Canonical copies stay in `examples/.linear/`.

---

## 1. Bootstrap (every fresh session)

**Goal:** populate `.linear/config.json` once; then reuse UUIDs without re-listing.

1. Read `../../../.linear/config.json`. If absent or missing keys, continue. Remember whether this session is **first initialization** (no valid config before step 9).
2. **Teams:** `list_teams { limit: 50 }`. Pick the default team; cache `default_team` (name/key like `QAI`) and `team_id` (UUID).
3. **Project:**
   - If `current_project` is set and `projects.{key}.id` exists: validate with `get_project { query: id }`. If `name` differs, silently update cache. If 404, re-resolve.
   - Else: `list_projects { team, limit: 50 }` using the team's **key** or **name** from step 2 (for example `EDV`). Do **not** pass `team_id` here — some workspaces return `400` when `team` is a UUID. Present to user, get pick, persist `id`, `name`, `team`, `team_id`.
4. **States** (per team): `list_issue_statuses { team }`. Map by `type`:
   - `backlog` → status with type `backlog`.
   - `todo` → type `unstarted` (often named "Todo").
   - `in_progress` → type `started`.
   - `done` → type `completed`.
   - `cancelled` → type `canceled`.
   - If multiple statuses share a type, pick the closest by name.
   - Persist under `states.{team}.{key}`.
5. **Labels:** `list_issue_labels { limit: 250 }`. Locate canonical labels by name:
   - Workspace-scope (omit `teamId` when creating): `ai/created`, `ai/updated`, `ai/needs-review`, `blocked`, `type/feature`, `type/bug`, `type/chore`, `type/spike`, `type/docs`.
   - Project-area labels (optional team-scope): `area/{domain}` per project.
   - Create missing ones via `create_issue_label { name, color }`. For label groups (`ai`, `type`, `area`), create the group first via `create_issue_label { name: "ai", isGroup: true }`, then create children with `parent: "ai"`.
   - Persist UUIDs under `labels.*`.
6. **Milestones:** `list_milestones { project }` → cache any pre-existing milestones under `projects.{key}.milestones.{slug}` (key = user-friendly slug like `v0`). **No `limit` or other params** — the tool only accepts `project`; extra fields cause a validation error.
7. **PRD doc:** if `projects.{key}.prd_doc_id` missing, `list_documents { projectId, query: "PRD", limit: 5 }`. If a doc titled `PRD: {Project}` exists, cache its id. Else leave null; will be created on first plan approval.
8. **PRD freshness check (drift detection):** when `prd_doc_id` is set, call `list_documents { projectId, query: "PRD", limit: 1 }`. This returns metadata (including `updatedAt`) **without the full body** — cheap. Compare three timestamps:
   - `remote.updatedAt` — from the response.
   - `local.mtime` — `stat .linear/prds/{slug}.md` on disk.
   - `prd_last_synced_at` — from `projects.{key}.prd_last_synced_at` in `.linear/config.json` (null on first run).

   Decision matrix:

   | Condition | Meaning | Action |
   |---|---|---|
   | `prd_last_synced_at` is null | First-ever sync | If `prd_doc_id` set: `get_document { id }` → write `.linear/prds/{slug}.md` → set `prd_last_synced_at` to `remote.updatedAt`. If `prd_doc_id` null: leave alone; will create on first plan approval. |
   | `remote.updatedAt ≤ prd_last_synced_at` AND `local.mtime ≤ prd_last_synced_at` | Both sides unchanged since last sync | No-op. Use local. |
   | `remote.updatedAt > prd_last_synced_at` AND `local.mtime ≤ prd_last_synced_at` | **Remote-only drift** | Silent auto-pull: `get_document { id }` → overwrite local → update `prd_last_synced_at`. Inform user one-liner: "Pulled remote PRD updates from {date}." |
   | `remote.updatedAt ≤ prd_last_synced_at` AND `local.mtime > prd_last_synced_at` | **Local-only drift** (unpushed edits) | Flag for sync at next plan-approval prompt. Continue with local. |
   | `remote.updatedAt > prd_last_synced_at` AND `local.mtime > prd_last_synced_at` | **Conflict — both moved** | Stop. Show user `remote.updatedAt`, `local.mtime`, optionally a one-call `get_document` diff. Ask: keep local / pull remote (overwrite local) / open both for manual merge. **Never auto-resolve.** |

   On any successful `save_document` or `get_document → write local`, update `projects.{key}.prd_last_synced_at` to the returned `updatedAt`.

9. Write `.linear/config.json` back to disk.
10. **First-init cleanup** (only when step 9 created or fully populated config for the first time — not on routine re-bootstrap):
    - Delete `.linear/config.example.json` if present.
    - Delete `.linear/prds/_template.md` if present.
    - Do not delete working PRDs (`.linear/prds/{slug}.md`). Shape reference: `examples/.linear/config.example.json` and `examples/.linear/prds/_template.md`.

**Failure handling:** any 401/403 → stop and tell the user to re-auth the Linear MCP. Never silently fall back. Do not run step 10 if bootstrap failed before step 9 completed.

---

## 2. Plan mode

**Goal:** decide / update the PRD and milestones for the active project, without spamming issues.

1. Confirm the active project (single AskQuestion). If user names a different one, route to project resolution (§1 step 3).
2. Read `../../../.linear/prds/{current_project}.md`. If missing:
   - If `prd_doc_id` set: `get_document { id: prd_doc_id }` once; write content to disk.
   - Else: start from the master PRD template ([TEMPLATES.md](TEMPLATES.md)).
3. Iterate on the markdown locally with the user.
4. **Before sync** ask: "Plan approved — sync PRD to Linear doc `{prd_doc_id or new}`?"
5. On approval:
   - `save_document { id: prd_doc_id, content: <markdown> }` for updates.
   - `save_document { project, title: "PRD: {Project}", content }` to create; persist returned id to `prd_doc_id`.
6. For new epics introduced in the plan: `save_milestone { project, name }` per milestone; persist UUIDs under `projects.{key}.milestones.{slug}`.
7. **Issues are NOT created in plan mode** unless the user explicitly says so. (`save_issue` is an agent-mode tool.)

---

## 3. Agent mode (implementation)

**Goal:** convert one or more PRD requirements into Linear issues, work them, close them.

1. **Resolve milestone (epic) context** if applicable: read from config; else `list_milestones { project }` to pick.
2. **Create the issue:**
   ```
   save_issue {
     team: "<team-name-or-id>",
     project: "<project-id>",
     title: "[type] area: verb-led description",   // see NAMING.md
     description: "<≤250 words; TEMPLATES.md issue body>",
     state: "<states.{team}.todo>",
     labels: ["ai/created", "type/<type>", "area/<area>"],
     priority: 0|1|2|3|4,
     milestone: "<milestone-name-or-id>",          // optional
     parentId: "<parent-issue-id>",                 // optional sub-issue
     links: [{url, title}],                         // optional, append-only
     blockedBy: ["QAI-12"],                         // optional, append-only
     blocks: ["QAI-15"]                             // optional, append-only
   }
   ```
   **PRD check on create:** if the ticket introduces scope, reverses a decision, or belongs in **Plan map** / **Requirements** but is not there yet → edit `.linear/prds/{slug}.md` (at minimum `## Change log`: `YYYY-MM-DD — {identifier}: …`) and run §4 sync **before or immediately after** `save_issue`. Link the PRD doc in `links` when helpful.
3. **Start work:** `save_issue { id, state: "<states.{team}.in_progress>", labels: ["ai/created", "ai/updated", "type/<type>", "area/<area>"] }`. **Pass the full label set every time** — empirically, `save_issue` labels replace rather than append (see REFERENCE.md).
4. **Progress comments** (each ≤80 words):
   ```
   save_comment { issueId, body: "Done: …\nBlocked by: …\nNext: …" }
   ```
   Use `parentId` to reply within a thread.
5. **Scope change while in flight:**
   - `save_issue { id, title?, description? }` for title/body edits.
   - To split: create child issues with `parentId` set to the current issue id.
   - To cancel: `save_issue { id, state: "<states.{team}.cancelled>" }` + a comment with the reason.
   - Append a one-liner to `.linear/prds/{slug}.md` `## Change log`; `save_document { id, content }` to sync (§4).
6. **Complete:**
   - **PRD gate:** if this work changed requirements, architecture, runtime model, or a prior decision → update the relevant PRD sections + `## Change log` (`{identifier}: …`) and **sync via §4 before** marking Done. README/repo docs alone are not sufficient.
   - `save_issue { id, state: "<states.{team}.done>" }`.
   - Final `save_comment` linking PRs / commits / file paths (≤80 words).

---

## 4. PRD updates

**The PRD is canonical for strategy.** Issues and comments are for execution detail. If the PRD and a closed ticket disagree, the PRD should have been updated when the ticket closed — fix that drift immediately.

### When you MUST update the PRD

Update `.linear/prds/{slug}.md` **and** sync to Linear (`save_document`) in the **same session** when any of the following happen:

1. **New or changed decision** — stack, domain, architecture, non-goals, acceptance criteria, runtime model.
2. **New ticket for scope not in the PRD** — backlog/Todo issue for a capability, epic, or constraint not yet documented (at minimum add a **Change log** line when creating the issue).
3. **Scope change on an in-flight issue** — split, cancel, or materially rewrite title/body (step 5 in §3).
4. **Completing strategic work** — merging infra, control plane, or cross-cutting behavior that future agents must know (step 6 **PRD gate** in §3).
5. **Plan approval** — plan mode (§2).
6. **Superseding old text** — replace outdated PRD sections; do not leave contradictory **Requirements** / **Architecture** paragraphs.

**Optional (batch OK):** typo fixes, clarifications that do not change meaning, README-only ops notes with no strategic impact.

### How to update (same every time)

1. Edit `.linear/prds/{slug}.md` — touch the relevant section(s) and append to `## Change log`:
   - Format: `- YYYY-MM-DD — {identifier}: one-line summary` (e.g. `EDV-39: named tunnel on agents.qaily.lt`).
2. Run **pre-write guard** (below), then `save_document { id: prd_doc_id, content: <full markdown> }`.
3. Set `projects.{key}.prd_last_synced_at` to the returned `updatedAt`.

- **Source of truth:** `.linear/prds/{slug}.md` on disk, **after** the bootstrap freshness check (§1 step 8). Local is not authoritative until reconciled.
- **Sync:** `save_document { id: prd_doc_id, content: <full markdown> }` updates in place — no v2 doc spam, unlike Plane.
- **Pre-write guard:** immediately before `save_document`, re-check `list_documents { projectId, query: "PRD", limit: 1 }`. If `remote.updatedAt` is newer than `projects.{key}.prd_last_synced_at`, abort the write and run the conflict path below. This catches edits that landed in Linear between bootstrap and now.
- **Conflict path (both sides moved):**
  1. Tell the user there's a conflict, with `remote.updatedAt` and `local.mtime`.
  2. Optionally `get_document { id }` once and show a unified diff vs local.
  3. Ask: **keep local** (overwrite remote), **pull remote** (overwrite local), or **manual merge** (open both, agent waits).
  4. After resolution, update `prd_last_synced_at` to the new `remote.updatedAt`. Never auto-resolve.
- **After every successful sync** (write or pull): update `projects.{key}.prd_last_synced_at` to the `updatedAt` returned by Linear.
- **Cadence:** sync on plan approval, on every item in **When you MUST update** above, and before ending a session that touched strategy if bootstrap flagged local-only drift. Do not batch strategic PRD updates across sessions.
- **Inline anchored comments:** for review-style remarks, `save_comment { documentId, body }` creates an inline comment anchored to the relevant quoted text (Linear's anchored comment feature). To peek at recent reviewer activity without pulling the full body, `list_comments { documentId, orderBy: "updatedAt", limit: 3 }` is cheap.

---

## 5. `/continue` (pick next ticket)

See also [.cursor/commands/continue.md](../../commands/continue.md).

1. Bootstrap (§1).
2. **Todo queue:** `list_issues { project, state: "Todo", label: "ai/created", limit: 10, orderBy: "updatedAt" }`.
3. If non-empty: present numbered list with `identifier`, `title`, `priority`. Ask which. Default: highest priority, then oldest.
4. **Else backlog:** `list_issues { project, state: "Backlog", label: "ai/created", limit: 10 }`.
5. **Still empty:** offer to create a new issue, or rerun without the `ai/created` filter (with explicit consent).
6. On pick:
   - `save_issue { id, state: "In Progress" }`.
   - `get_issue { id, includeRelations: true }` — one call returns body + `blockedBy` + `relatedTo` + `parent`.
   - Read PRD section from `.linear/prds/{slug}.md` only if needed for that issue.

---

## 6. Context-saving call patterns

- **"What's planned for this project?"** → `list_issues { project, state: "Backlog,Todo", limit: 50 }`. Render titles + identifiers only.
- **"What was done recently?"** → `list_issues { project, state: "Done", updatedAt: "-P30D", limit: 50 }`. Titles + identifiers only.
- **"What's blocking me?"** → `get_issue { id, includeRelations: true }`. Single call.
- **"What does the PRD say about X?"** → read `.linear/prds/{slug}.md` from disk; grep section locally. Do NOT `get_document` for this.

---

## 7. End-to-end flow

```mermaid
flowchart TD
    user[User request] --> mode{Mode}
    mode -->|plan| boot[Read .linear/config.json]
    mode -->|agent| boot
    mode -->|continue| boot
    boot --> resolve[Resolve current project plus validate]
    resolve --> fresh[PRD freshness check via list_documents]
    fresh --> freshq{Drift verdict}
    freshq -->|none / remote-only| confirm{User confirms project}
    freshq -->|conflict| conflict[Show diff plus user decides keep/pull/merge]
    conflict --> confirm
    confirm -->|no| pick[list_projects then user picks]
    confirm -->|yes| readPRD[Read local PRD]
    pick --> readPRD
    readPRD --> branch{Plan or impl}
    branch -->|plan| draft[Edit local PRD]
    draft --> approve[User approves]
    approve --> guard[Pre-write guard re-checks remote updatedAt]
    guard --> syncDoc[save_document with id]
    syncDoc --> stamp[Update prd_last_synced_at]
    stamp --> ms[save_milestone for new epics]
    branch -->|impl| pickIssue[list_issues filtered limit 10]
    pickIssue --> start[save_issue state In Progress plus ai_updated]
    start --> rel[get_issue includeRelations once]
    rel --> work[Work]
    work --> note[save_comment short]
    note --> doneQ{Done}
    doneQ -->|no| work
    doneQ -->|yes| prdGate{Strategic PRD change?}
    prdGate -->|yes| prdSync[Edit local PRD plus save_document]
    prdSync --> prdStamp[Update prd_last_synced_at]
    prdStamp --> finish[save_issue state Done plus final comment]
    prdGate -->|no| finish
```

---

## 8. Anti-patterns

- Embedding the issue list inside the PRD ("static catalog"). Use `list_issues` filters instead.
- Creating a new PRD document on every edit. Always pass `id` to `save_document`.
- **Closing strategic issues or posting decision comments without updating and syncing the PRD.** Tickets are not a substitute for the PRD.
- **Ending a session after architecture/requirement changes with only README or code updated.** The PRD change log and relevant sections must match.
- Calling `list_teams` / `list_projects` / `list_issue_statuses` more than once per session.
- Loading full descriptions of completed issues into context for status overviews.
- Using `query` for things you can filter by `state` / `label` / `project` (server-side filters are cheaper).
- Hardcoding UUIDs anywhere outside `.linear/config.json`.
- Creating sub-issues more than 2 levels deep (split into sibling issues instead).

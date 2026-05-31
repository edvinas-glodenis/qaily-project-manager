---
name: linear-mcp-memory
description: >-
  Linear MCP as long-term LLM memory for Qaily. Linear Project = your project;
  Project Document = canonical PRD (true in-place updates via save_document);
  Milestone = epic; Issue (optionally with parentId) = task / sub-task.
  Bootstrap via .linear/config.json (UUID cache; rename-resilient).
  Enforces hard token limits (≤250 w issue body, ≤80 w comment),
  workspace-scope label groups (ai/*, type/*, area/*), Linear's native
  blocks/blockedBy/relatedTo for dependencies, and a PRD freshness check that
  detects local-vs-Linear drift before reading or writing the PRD.
  Use when planning, creating or updating issues, syncing PRDs, changing
  status, working in plan or agent mode, or when the user runs /continue.
---

# Linear MCP memory system (Qaily)

Treat **Linear** as the durable record of intent, scope and progress. Do not rely on chat alone for what is planned or what was done — mirror it here.

**The PRD is the main strategic document.** Linear issues track execution. When decisions, architecture, or scope change — or when you create tickets for work not yet reflected in the PRD — **update the PRD in the same session** (local file + `save_document` sync). Do not leave strategic truth only in closed tickets or chat.

## PRD-first rule (mandatory)

See [WORKFLOWS.md §4](WORKFLOWS.md) for the full checklist and sync steps. Summary:

| Trigger | PRD action |
|---------|------------|
| New strategic decision (stack, domain, architecture, scope pivot) | Update **Requirements** / **Architecture** / **Non-goals** + **Change log** → sync |
| Reversing or refining a prior PRD decision | Same + reference the issue id in the change-log line |
| Creating a ticket for scope **not already in the PRD** | Add a one-liner to **Change log** (or relevant section) **before or when** creating the issue → sync |
| Completing work that changes how the system works | Update affected PRD sections + **Change log** (`EDV-XX: …`) → sync **before or when** marking **Done** |
| New epic / milestone | Update **Plan map**; `save_milestone` if needed → sync |
| Plan-only iteration | Edit local PRD; sync on user approval (plan mode) |

**Anti-pattern:** closing issues, posting long comments, or updating README only — while the PRD still describes the old world. If bootstrap flagged **local-only drift** at session start, sync the PRD before ending the session when you touched strategy.

**Minimum sync:** one dated line in `## Change log` with the Linear identifier (e.g. `EDV-46: launchd services + health check`). Material changes also update **R*** requirements or **Architecture**.


- "Plan project X" / "/sprint-braintree" / "/plan-braintree" → plan mode.
- "Start work on QAI-12" / "Pick the next ticket" / "/continue" → agent mode.
- "What's blocking me?" / "Show the backlog for X" / "What was done this week?" → status queries (read-only, server-side filtered).
- "Update the PRD with this decision" / "Sync the plan" → PRD sync.
- "Cancel QAI-12 because Y" / "Split this into sub-tasks" → scope changes.

## Mapping

| Mental model | Linear |
|--------------|--------|
| Project | **Project** |
| PRD | **Document** attached to that project (one canonical doc per project; updated in place via `save_document` with `id`) |
| Epic / phase | **Milestone** within the project |
| Task / ticket | **Issue** |
| Sub-task | **Issue** with `parentId` set (max 2 levels) |
| Dependency | `blocks` / `blockedBy` / `relatedTo` on issues; `duplicateOf` when one issue supersedes another |
| Decision log entry | Issue or project **comment** (≤80 words) + **PRD `## Change log` one-liner (required)** + `save_document` sync when strategic |

MCP server name in Cursor: **user-Linear** (configured at user scope in `~/.cursor/mcp.json`; project-level `.cursor/mcp.json` does not need to redeclare it).

## Bootstrap (every fresh session, before any other Linear MCP call)

Full step-by-step: [WORKFLOWS.md §1](WORKFLOWS.md). Summary:

1. Read [.linear/config.json](../../../.linear/config.json) (shape: [examples/.linear/config.example.json](../../../examples/.linear/config.example.json); local `.linear/config.example.json` is removed after first init).
2. Resolve and cache anything missing once: team, project, issue statuses, label set, milestones, `prd_doc_id`.
3. Rename-resilience: `get_project { query: id }` to refresh display name; 404 → re-bootstrap that entry.
4. **PRD freshness check** (cheap `list_documents` metadata call) — see [WORKFLOWS.md §1 step 8](WORKFLOWS.md). Detects local ↔ Linear drift before any PRD read or write.
5. Reuse cached IDs and the freshness verdict for the rest of the session — never re-list during a session.

## Project resolution (multi-project)

- `.linear/config.json` has `projects.{key}` entries and a `current_project` pointer.
- At the start of every plan / agent / `/continue` flow, **confirm the project with the user** unless they explicitly named one:
  > "I'll treat this as part of project **{name}** ({key}). Correct?"
- If user names a different project: try the `projects` map first; if absent, `list_projects { query }` and add to the config after confirmation.

## Plan mode

Full step-by-step: [WORKFLOWS.md §2](WORKFLOWS.md). Key rules:

- Iterate on the local PRD `.linear/prds/{current_project}.md` (after the freshness check); ask for approval before pushing to Linear.
- Sync via `save_document { id: prd_doc_id, content }` (in-place update). Create only if `prd_doc_id` is null.
- New epics → `save_milestone { project, name }` per milestone; cache UUIDs.
- **Do not auto-create issues** in plan mode — issues are created when implementation starts.

## Agent mode (implementation)

Full step-by-step: [WORKFLOWS.md §3](WORKFLOWS.md). Key rules:

- Create issue with `save_issue` (mandatory fields per [NAMING.md](NAMING.md); body template per [TEMPLATES.md](TEMPLATES.md)). If the ticket encodes **new scope or a decision** not in the PRD, update `.linear/prds/{slug}.md` and sync **in the same session** (see PRD-first rule above).
- Start work: `save_issue { id, state: "In Progress", labels: [full set] }`. **Always pass the full label set** — the MCP replaces labels in practice (see [REFERENCE.md](REFERENCE.md)).
- Progress: `save_comment` ≤80 words, structured `Done / Blocked / Next`. Reply via `parentId`.
- Scope change: update title/body, split via `parentId`, or cancel + reason. **Always** append a one-liner to PRD `## Change log` and `save_document` sync (§4).
- Done: update PRD if the work changed requirements, architecture, or decisions (§4) → `save_issue { id, state: "Done" }` + final `save_comment` linking PRs / commits / paths. **Do not mark Done on strategic work without PRD synced.**

## `/continue` workflow

See [.cursor/commands/continue.md](../../commands/continue.md) and [WORKFLOWS.md §5](WORKFLOWS.md). Summary:

1. Bootstrap (including freshness check).
2. `list_issues { project, state: "Todo", label: "ai/created", limit: 10, orderBy: "updatedAt" }` → numbered shortlist.
3. Empty → repeat with `state: "Backlog"`.
4. User picks → `save_issue { id, state: "In Progress" }` → `get_issue { id, includeRelations: true }` (single call returns blockers + related). Read the PRD section locally only if needed.

## Context discipline (token rules)

- **Issue body ≤ 250 words**, **comment ≤ 80 words**. Hard caps.
- **Cache UUIDs once per session.** Never re-list teams / labels / states / milestones during a session.
- **Local PRD is a freshness-checked working copy**, not an absolute source of truth. The freshness check at bootstrap reconciles it with Linear; only after that may the agent treat the local file as authoritative for the session. See [WORKFLOWS.md §1 step 8](WORKFLOWS.md) and [§4](WORKFLOWS.md).
- **List calls** always include server-side filters and `limit ≤ 25` for context-bound flows.
- **`get_issue` with `includeRelations: true`** only at start-of-work — pulls blockers / related in one call instead of N.
- **Recently-done overview:** `list_issues { state: "Done", updatedAt: "-P30D", limit: 25 }` returns titles + identifiers; never load descriptions of completed work in bulk.
- **Comments:** `list_comments { issueId, orderBy: "updatedAt", limit: 3 }` — last few are usually sufficient.
- **Cross-references** use Linear identifiers (`QAI-123`), never UUIDs.

## Labels

Canonical label groups are **workspace-scope**: `ai/*`, `type/*`, `area/*`. Some labels may render flat (no parent group) in older workspaces because children were created before the group existed — both forms work for filtering; details and the fix are in [REFERENCE.md](REFERENCE.md) troubleshooting.

## Subagent delegation

Use a subagent (readonly) instead of the main agent when the work would dump >2 K tokens of structured listing data into context:

- **Indexer:** broad project map (`list_issues` filtered) → returns compact `[{identifier, title, state, parentId, labels}]`.
- **PRD section reader:** reads only the relevant 100–300 words from `.linear/prds/{slug}.md`.
- **Bulk sync:** state changes across many issues; only the digest returns to main.
- **Cross-project search:** `list_issues { query }` workspace-wide → compact match list.

Rule: subagent prompts are self-contained (project_id + filters + return shape). Main agent only sees the digest.

## References

- Step-by-step: [WORKFLOWS.md](WORKFLOWS.md)
- Copy-paste bodies: [TEMPLATES.md](TEMPLATES.md)
- MCP tool surface: [REFERENCE.md](REFERENCE.md)
- Names, labels, mandatory fields: [NAMING.md](NAMING.md)

## Handoffs

If the repo uses [Handoffs/](../../../Handoffs/), add a one-line note when a large epic / PRD sync completes (date, project, what changed).

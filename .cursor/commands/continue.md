# /continue — Next Linear ticket (Qaily)

Use the **user-Linear** MCP server and the skill **linear-mcp-memory** (`.cursor/skills/linear-mcp-memory/SKILL.md`). Full step-by-step: [WORKFLOWS.md](../skills/linear-mcp-memory/WORKFLOWS.md) §5.

## Steps

1. **Bootstrap (incl. PRD freshness check)**
   Read `.linear/config.json`. If any key is missing (`current_project`, `projects.{key}.id`, `team_id`, `states.{team}.*`, `labels.ai_created`), run the bootstrap flow in WORKFLOWS.md §1: list teams, list project, list issue statuses, list issue labels (create missing canonical labels), validate the project id with `get_project` (rename-resilience). Then run the **PRD freshness check** (WORKFLOWS.md §1 step 8): `list_documents { projectId, query: "PRD", limit: 1 }` and compare `remote.updatedAt` ↔ local mtime ↔ `projects.{key}.prd_last_synced_at`. Silent auto-pull on remote-only drift; stop and ask on conflict; flag local-only drift for the next sync prompt. On **first initialization**, after writing config, delete `.linear/config.example.json` and `.linear/prds/_template.md` (WORKFLOWS.md §1 step 10). Do not proceed past bootstrap with an unresolved conflict.

2. **Confirm active project**
   "I'll pick from project **{name}** ({current_project}). Correct?" — if no, run project resolution (WORKFLOWS.md §1 step 3).

3. **Todo queue (server-side filtered)**
   ```
   list_issues {
     project: "<projects.{key}.id>",
     state: "<states.{team}.todo>",
     label: "ai/created",
     limit: 10,
     orderBy: "updatedAt"
   }
   ```

4. **If Todo has items**
   Show a **numbered list** with `identifier`, `title`, `priority`. Ask which to work on. Default: **highest priority** (1=Urgent → 4=Low; 0=None last), then **oldest** by `updatedAt`.

5. **If Todo is empty — Backlog**
   Same call with `state: "<states.{team}.backlog>"`.

6. **If both pools are empty**
   Say there are no `ai/created` items in Todo or Backlog. Offer to create a new issue, or (with explicit user consent) re-run without the `ai/created` filter.

7. **On selection**
   - `save_issue { id, state: "<states.{team}.in_progress>", labels: ["ai/updated"] }`.
   - `get_issue { id, includeRelations: true }` — single call pulls description + `blockedBy` + `relatedTo` + `parent`.
   - If the issue needs PRD context, read the relevant section from `.linear/prds/{current_project}.md`. The bootstrap freshness check (step 1) has already reconciled local with Linear, so the local file is trusted for this session. Do NOT call `get_document` again unless the local file is missing or the user reports a mid-session edit in the Linear UI.

8. **Context limit**
   After picking, load **only** that issue's full body and its direct relations. Do not keep large `list_issues` payloads in context.

9. **PRD sync (when work changes strategy)**
   If implementation creates tickets, reverses decisions, or completes work that changes requirements/architecture → update `.linear/prds/{current_project}.md` and `save_document` per WORKFLOWS.md §4 **in the same session**. Do not mark strategic issues **Done** without PRD synced.

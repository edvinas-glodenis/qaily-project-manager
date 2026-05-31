# Qaily Project Manager

> AI-native project memory for Cursor + Linear.

A Cursor Agent Skill plus the surrounding workflow that turns **Linear** into long-term memory for any Cursor project. The agent plans, executes, and ships work against a durable record — no chat-only state, no token-bloated re-listings, no PRD drift.

Part of the [Qaily](https://qaily.ai) ecosystem of practical, AI-native tooling for QA and engineering teams.

---

## What it gives you

| Piece | Path | Purpose |
|---|---|---|
| **Skill** | `.cursor/skills/linear-mcp-memory/` | The mental model + workflows the agent follows: plan mode, agent mode, PRD sync, drift detection. |
| **Command** | `.cursor/commands/continue.md` | `/continue` — pick the next ticket, mark it in-progress, pull its blockers in one call. |
| **Config skeleton** | `examples/.linear/config.example.json` | Local UUID cache + session bootstrap state. UUIDs are stable across Linear renames. |
| **PRD template** | `examples/.linear/prds/_template.md` | The canonical PRD structure (vision, requirements, plan map, change log). |
| **Installer** | `scripts/install.sh` | Drops the skill + command into any Cursor project, either as a copy or a symlink. |

---

## Why it exists

LLM agents lose context the moment a chat closes. Without an external memory, every session starts from zero — re-reading files, re-listing tickets, re-deriving the same plan.

This skill makes **Linear** the durable record:

- **Project** = your project.
- **Project Document** = canonical PRD, updated **in place** via `save_document` (no v2 doc spam, unlike Plane).
- **Milestone** = epic.
- **Issue** (optionally with `parentId`) = task / sub-task.
- `blocks` / `blockedBy` / `relatedTo` / `duplicateOf` = dependency edges.

Hard token caps (≤250 w issue body, ≤80 w comment), cached UUIDs, server-side filters, and a **PRD freshness check** at bootstrap keep the context window lean and the local PRD honest about drift with Linear.

---

## Requirements

- **Cursor** desktop with Agent Skills enabled.
- A **Linear workspace** and the **Linear MCP server** authenticated as `user-Linear` in `~/.cursor/mcp.json` (user-scope, not per-project).
- One Linear team. One Linear project per "product / stream" you want to track.
- `git`, `bash`, and standard POSIX tools for the installer.

---

## Install into an existing Cursor project

```bash
git clone https://github.com/qaily/qaily-project-manager.git
cd qaily-project-manager
./scripts/install.sh /path/to/your/cursor/project
```

For live updates (symlink the skill instead of copying):

```bash
./scripts/install.sh /path/to/your/cursor/project --symlink
```

What lands in the target project:

- `.cursor/skills/linear-mcp-memory/` (skill — copied or symlinked)
- `.cursor/commands/continue.md` (command — copied or symlinked)
- `.linear/config.example.json` (seed-only — removed after first bootstrap)
- `.linear/prds/_template.md` (seed-only — removed after first bootstrap)

The installer never overwrites existing `.linear/config.json` or working PRDs. Canonical templates always remain in this repo under `examples/.linear/`. After the first bootstrap, the agent deletes the seeded `.linear/config.example.json` and `.linear/prds/_template.md` so git only sees ignored runtime files (`config.json`, `{slug}.md` PRDs).

---

## First session after install

1. Open the target project in Cursor.
2. Ask the agent to "bootstrap Linear memory" or run `/continue`. The skill auto-loads on plan / agent / `/continue` flows.
3. The agent will:
   - Resolve your team, default project, issue statuses, and canonical labels.
   - Cache UUIDs in `.linear/config.json` (rename-resilient).
   - Detect the canonical PRD doc (or offer to create one on first plan approval).
   - Run the **PRD freshness check** to reconcile any drift between Linear and the local `.linear/prds/{slug}.md` mirror.
4. From there, plan mode iterates on the PRD locally and syncs in place; agent mode creates / runs / closes issues.

On first bootstrap the agent also removes installer seeds (`.linear/config.example.json`, `.linear/prds/_template.md`). Add `.linear/` to your project `.gitignore` (see this repo's `.gitignore`) so `config.json` and working PRDs are never committed.

Full mental model: read [`.cursor/skills/linear-mcp-memory/SKILL.md`](.cursor/skills/linear-mcp-memory/SKILL.md).

---

## How drift detection works

Local PRD (`.linear/prds/{slug}.md`) is the working copy. Linear's project document is the published copy. They will drift the moment a human edits Linear's UI, a teammate pushes a change, or an agent fails to write back.

At every bootstrap the agent runs a cheap `list_documents` metadata call and compares three timestamps: remote `updatedAt`, local file mtime, and the cached `prd_last_synced_at`. Verdict:

- **Both unchanged** → no-op.
- **Remote-only drift** → silent auto-pull + one-line notice.
- **Local-only drift** → flagged for the next sync prompt.
- **Both moved (conflict)** → stop, show diff, user picks keep / pull / merge. Never auto-resolved.

Full decision matrix: [`.cursor/skills/linear-mcp-memory/WORKFLOWS.md`](.cursor/skills/linear-mcp-memory/WORKFLOWS.md) §1 step 8.

---

## Conventions

- **No raw UUIDs** in user-facing text. Always use Linear identifiers (`QAI-12`).
- **Issue bodies ≤ 250 words; comments ≤ 80 words.** Hard caps.
- **One canonical PRD doc per project.** Updated in place via `save_document { id, content }`. **Keep it current:** any strategic decision, new scoped ticket, or completed cross-cutting work must update the PRD (sections + change log) in the same session — not only Linear issues or README.
- **No issue lists embedded in PRDs.** Use `list_issues` with filters.
- **Cache once per session.** Never re-list teams / labels / states / milestones mid-session.

See [`.cursor/skills/linear-mcp-memory/NAMING.md`](.cursor/skills/linear-mcp-memory/NAMING.md) for the full naming, label, and mandatory-field rules.

---

## Repo layout

```
qaily-project-manager/
├── .cursor/
│   ├── skills/linear-mcp-memory/   # The skill (5 markdown files)
│   └── commands/continue.md        # /continue Cursor command
├── examples/
│   └── .linear/
│       ├── config.example.json     # UUID cache template
│       └── prds/_template.md       # PRD template
├── scripts/
│   └── install.sh                  # Install into a target project
├── CHANGELOG.md
├── LICENSE
└── README.md
```

---

## Roadmap

- Update / uninstall verbs in `install.sh`.
- Optional GitHub Action: lint PRDs and surface unsynced local edits.
- Workspace-scope label bootstrapper (creates the `ai/*`, `type/*`, `area/*` groups idempotently).
- Companion skill for cycle / sprint planning.

---

## License

MIT — see [LICENSE](LICENSE).

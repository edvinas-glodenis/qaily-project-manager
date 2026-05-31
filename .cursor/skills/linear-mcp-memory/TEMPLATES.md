# Templates (AI-friendly, low token cost)

Plain structure, short lines, bullets over prose. Hard caps enforced.

## Issue description (`save_issue.description`) — ≤250 words

Linear renders Markdown. Use literal newlines (no `\n` escapes).

```text
Goal: One-sentence outcome.

Context:
- Project: {Project name}
- Milestone: M{n} {name}
- PRD: .linear/prds/{slug}.md#section-anchor

Acceptance:
- [ ] Criterion 1
- [ ] Criterion 2
- [ ] Criterion 3

Notes for AI:
- Paths: path/to/file.ts, path/to/other.md
- Constraints: ...
- Out of scope: ...
- **PRD:** if this issue encodes new scope or changes a prior decision, add a line to `.linear/prds/{slug}.md` `## Change log` and sync (WORKFLOWS.md §4) when creating or before Done.
```

When the issue is a sub-task, replace `Goal` with `Sub-goal` and reference the parent's identifier (e.g. `Parent: QAI-12`).

---

## Progress / completion comment (`save_comment.body`) — ≤80 words

```text
Done: ...
Blocked by: ... (or "none")
Next: ...
```

Final completion comment:

```text
Done: implemented and verified.
Artifacts:
- PR: <url>
- Files: path/a.ts, path/b.ts
- Notes: <one-line caveat or "none">
```

---

## Master PRD: `.linear/prds/{project-slug}.md`

This file is the **source of truth**; Linear's project document is the published copy.

```markdown
# {Project Name} — PRD

Linear project: {Project Name}
Last updated: YYYY-MM-DD

## Vision
2–4 sentences. Why this exists, who it serves, what success looks like.

## Problem
The pain or gap this product addresses.

## Goals
- ...
- ...

## Non-goals
- ...

## Requirements
Numbered, stable identifiers (`R1`, `R2`, …) so issues can reference them.

1. **R1** — ...
2. **R2** — ...

## Acceptance criteria (release-level)
- [ ] AC1
- [ ] AC2

## Plan map (milestones, not issues)
| Milestone | Goal | Status |
|-----------|------|--------|
| M0 — Setup | ... | planned |
| M1 — MVP   | ... | planned |
| M2 — Polish| ... | planned |

> Issue lists are **not** mirrored here. Use `list_issues { project, milestone, state }` to query. The plan map only fixes scope at the milestone level.

## Architecture (optional)
Short. Paths, key components, external dependencies.

## References
- Repo paths: ...
- External docs: ...

## Change log
- YYYY-MM-DD — what changed and why (one line each)
```

---

## Optional per-milestone PRD: `.linear/prds/{project-slug}-{milestone}.md`

Use only when a milestone is large enough to warrant its own deep spec. Link from master PRD's plan map.

```markdown
# {Project Name} — M{n} {Milestone Name}

Parent PRD: ./{project-slug}.md
Linear milestone: M{n} {Milestone Name}
Last updated: YYYY-MM-DD

## Goal
One paragraph.

## Scope
- In: ...
- Out: ...

## Requirements (extends parent)
1. **R{n}.1** — ...
2. **R{n}.2** — ...

## Acceptance criteria
- [ ] ...
- [ ] ...

## Technical notes
Paths, APIs, dependencies.

## Change log
- YYYY-MM-DD — ...
```

---

## Linear document content (what gets passed to `save_document.content`)

Pass the **same markdown** as the local PRD file — Linear's document editor renders Markdown directly. No HTML wrapping required.

```
save_document {
  id: prd_doc_id,            // existing doc → in-place update
  content: <full markdown of .linear/prds/{slug}.md>
}
```

When creating for the first time:

```
save_document {
  project: "<project name or id>",
  title: "PRD: {Project Name}",
  content: <markdown>,
  icon: ":scroll:"            // optional
}
```

---

## Issue title formula

`[{type}] {area}: {verb-led description}`

Examples:
- `[feat] reporter: stream Playwright events to JSON`
- `[chore] brand: replace placeholder logo on landing page`
- `[bug] reporter: fix crash on empty test suite`
- `[docs] content: add Medium article on AI-readable reports`
- `[spike] reporter: evaluate llms.txt spec compatibility`

Keep ≤80 chars. Imperative mood. Lower case after the type/area prefix unless proper noun.

---

## Milestone naming

`M{n}: {Title}` — e.g. `M0: Setup`, `M1: MVP reporter`, `M2: Polish`.

`save_milestone.description`: 1–2 sentences plus a bullet list of the milestone's acceptance criteria. ≤120 words.

```text
Goal: <one sentence>

Acceptance:
- [ ] ...
- [ ] ...
```

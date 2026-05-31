# Changelog

All notable changes to Qaily Project Manager are recorded here. Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versioning follows [SemVer](https://semver.org).

## [Unreleased]

### Changed
- **PRD-first rule:** SKILL.md, WORKFLOWS.md §3–§4, NAMING.md, `/continue`, and TEMPLATES.md now require PRD update + `save_document` sync when creating scoped tickets, changing decisions, or completing strategic work — not only on plan approval.
- Bootstrap first-init cleanup: agent deletes `.linear/config.example.json` and `.linear/prds/_template.md` after writing `config.json` (canonical copies stay in `examples/.linear/`).
- `.gitignore`: ignore all of `.linear/prds/` and `.linear/config.example.json`; removed `!.linear/prds/_template.md` exception that caused the template to appear as an untracked file.

### Added
- Extracted from the `qaily-project` brain into a standalone repo.
- `linear-mcp-memory` skill (SKILL.md, WORKFLOWS.md, REFERENCE.md, NAMING.md, TEMPLATES.md).
- `/continue` Cursor command for picking the next ticket.
- `examples/.linear/config.example.json` — UUID cache + bootstrap state template.
- `examples/.linear/prds/_template.md` — canonical PRD structure.
- `scripts/install.sh` — copy or symlink the skill + command into a target Cursor project.
- PRD freshness check at bootstrap (decision matrix: no-op, remote-only auto-pull, local-only flag, conflict prompt).
- Pre-write guard on `save_document` to catch remote edits that landed between bootstrap and write.
- `prd_last_synced_at` and `prd_last_synced_hash` per-project state in the config skeleton.

### Notes
- This is a pre-1.0 release. Interface is stable for the listed features but may evolve as the skill is dogfooded across more Qaily projects.
